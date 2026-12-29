# Be sure to restart your server when you modify this file.

# Tells browsers what a page may load. See docs/caching.md and SECURITY.md, and
# https://guides.rubyonrails.org/security.html#content-security-policy-header

# The two inline scripts of javascript_importmap_tags. They are allowed by hash, not by nonce, because
# pages cached for visitors are shared and have no session.
inline_script_hashes = lambda do
  importmap = Rails.application.importmap.to_json(resolver: ApplicationController.helpers)
  [ importmap, 'import "application"' ].map { |script| "sha256-#{Digest::SHA256.base64digest(script)}" }
end

Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src     :self
    policy.script_src      :self, inline_script_hashes
    # Turbo and Trix add <style> elements, and some views use style attributes.
    policy.style_src       :self, :unsafe_inline
    # Trix previews a picture from a blob: URL while it uploads.
    policy.img_src         :self, :data, :blob
    policy.object_src      :none
    policy.base_uri        :self
    policy.form_action     :self
    policy.frame_ancestors :self
    policy.report_uri      "/csp-violation-reports"
  end

  # Report violations without blocking anything. Remove this line to enforce the policy.
  config.content_security_policy_report_only = true
end
