# YJIT (Yet Another Just-In-Time compiler) configuration and monitoring
# YJIT is automatically enabled in Rails 8.1+ with Ruby 3.3+

if defined?(RubyVM::YJIT)
  Rails.application.config.after_initialize do
    if RubyVM::YJIT.enabled?
      Rails.logger.info "YJIT is enabled"
    else
      Rails.logger.warn "YJIT is available but not enabled. Set RUBY_YJIT_ENABLE=1 to enable."
    end
  end
else
  Rails.logger.info "YJIT is not available in this Ruby version (requires Ruby 3.3+)"
end
