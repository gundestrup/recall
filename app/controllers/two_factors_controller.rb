# frozen_string_literal: true

# Lets users turn two-step sign-in on and off for their own account. Nobody has to use it.
class TwoFactorsController < ApplicationController
  include RateLimited

  before_action :authenticate_user!
  before_action :no_store
  throttle to: 10, within: 1.hour, name: "two_factor/ip", only: %i[create destroy]

  def show
    return if current_user.otp_required_for_login

    # Kept until it is turned on, so that reloading the page does not spoil the code already scanned.
    current_user.update_columns(otp_secret: nil) unless readable_secret?
    current_user.tap { |user| user.otp_secret ||= User.generate_otp_secret }.save!(validate: false)
    @secret = current_user.otp_secret
    @uri = current_user.otp_provisioning_uri(current_user.email, issuer: "iReCALL")
  end

  def create
    unless current_user.valid_password?(params[:current_password]) && current_user.validate_and_consume_otp!(params[:otp_attempt])
      return redirect_to two_factor_path, status: :see_other, alert: t("flash.two_factor.wrong")
    end

    current_user.otp_required_for_login = true
    @codes = current_user.generate_otp_backup_codes!
    current_user.save!(validate: false)
    render :codes
  end

  def destroy
    unless current_user.valid_password?(params[:current_password])
      return redirect_to two_factor_path, status: :see_other, alert: t("flash.two_factor.wrong_password")
    end

    current_user.disable_two_factor!
    redirect_to two_factor_path, status: :see_other, notice: t("flash.two_factor.off")
  end

  private

  def readable_secret?
    current_user.otp_secret
    true
  rescue ActiveRecord::Encryption::Errors::Decryption
    false
  end
end
