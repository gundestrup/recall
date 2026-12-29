# frozen_string_literal: true

# Admins make and revoke the keys for programs.
class Admin::ApiKeysController < Admin::AdminController
  skip_load_and_authorize_resource
  authorize_resource class: ApiKey

  before_action :no_store

  def index
    load_keys
    @api_key = ApiKey.new
  end

  # The new key is rendered, not redirected to: it must not pass through the session cookie.
  def create
    @api_key = ApiKey.new(params.expect(api_key: [ :name ]).merge(user: current_user))
    created = @api_key.save
    load_keys
    render :index, status: created ? :ok : :unprocessable_content
  end

  # Revoked keys stay in the list, as a record of what there was.
  def destroy
    ApiKey.find(params[:id]).revoke!

    redirect_to admin_api_keys_path, status: :see_other, notice: t("flash.admin.api_key_revoked")
  end

  private

  def load_keys
    @api_keys = ApiKey.includes(:user).order(created_at: :desc).to_a
  end
end
