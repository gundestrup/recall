# frozen_string_literal: true

# Turns sign-up on and off.
class Admin::SiteSettingsController < Admin::AdminController
  skip_load_and_authorize_resource

  def update
    setting = SiteSetting.instance
    setting.update!(params.expect(site_setting: [ :allow_signups ]))

    redirect_to admin_root_path, status: :see_other,
      notice: t(setting.allow_signups? ? "flash.admin.signup_enabled" : "flash.admin.signup_disabled")
  end
end
