# frozen_string_literal: true

class Users::RegistrationsController < Devise::RegistrationsController
  include RateLimited

  before_action :ensure_signups_allowed, only: %i[new create]
  before_action :refuse_programs, only: :create

  throttle to: 5, within: 1.hour, name: "signups/ip", only: :create
  # Before the limit for the whole site, so that programs cannot use it up.
  before_action :check_turnstile, only: :create
  # Only the sign-up form may load the widget from Cloudflare.
  content_security_policy only: %i[new create], if: -> { Turnstile.enabled? } do |policy|
    policy.script_src(*policy.directives["script-src"], Turnstile::ORIGIN)
    policy.frame_src :self, Turnstile::ORIGIN
  end
  # Every sign-up sends an email. A flood from many addresses would use up the mail quota and get the site marked as
  # a sender of spam.
  throttle to: 100, within: 1.day, name: "signups/site", only: :create, by: -> { "everyone" }

  before_action :keep_last_admin, only: :destroy
  throttle to: 10, within: 1.hour, name: "account_deletion/ip", only: :destroy

  # Someone at an unlocked computer must not be able to delete the account.
  def destroy
    return super if resource.valid_password?(params[:current_password])

    redirect_to edit_user_registration_path, status: :see_other, alert: t("flash.users.delete_needs_password")
  end

  private

  # Devise would answer "has already been taken", which tells anyone who has an account. Answer as for a new
  # address instead, and tell the owner of the address by email.
  def respond_with(record, *args)
    return super unless action_name == "create" && record.errors.of_kind?(:email, :taken)

    record.errors.delete(:email, :taken)
    return super if record.errors.any?

    tell_owner(record.email)
    set_flash_message! :notice, :signed_up_but_unconfirmed
    expire_data_after_sign_in!
    redirect_to after_inactive_sign_up_path_for(record), status: Devise.responder.redirect_status
  end

  def tell_owner(email)
    owner = User.find_for_authentication(email: email)
    return unless owner

    # Who never followed the first link gets it again.
    owner.confirmed? ? AccountMailer.already_registered(owner).deliver_later : owner.send_confirmation_instructions
  end

  def ensure_signups_allowed
    return if SiteSetting.allow_signups?

    redirect_to new_user_session_path, status: :see_other, alert: t("flash.users.sign_up_closed")
  end

  # The form has a field that people cannot see. The message is for someone whose browser filled it in.
  def refuse_programs
    return if params[:website].blank?

    logger.warn "[SignUp] Refused #{request.remote_ip}: the hidden field was filled in"
    redirect_to new_user_registration_path, status: :see_other, alert: t("flash.users.sign_up_refused")
  end

  def check_turnstile
    return unless Turnstile.enabled?
    return if Turnstile.passed?(params["cf-turnstile-response"], request.remote_ip)

    logger.warn "[SignUp] Refused #{request.remote_ip}: Turnstile did not pass"
    redirect_to new_user_registration_path, status: :see_other, alert: t("flash.users.sign_up_not_verified")
  end

  def keep_last_admin
    return unless current_user&.last_admin?

    redirect_to edit_user_registration_path,
      alert: t("flash.users.last_admin")
  end
end
