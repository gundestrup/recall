# frozen_string_literal: true

# Logs what browsers report under the Content-Security-Policy. Anyone can post here, so the size and
# rate are limited and every value is shortened and quoted. It doesn't inherit from ApplicationController,
# because reports would then use up the visitor's own request limit.
class CspViolationReportsController < ActionController::Base # NOSONAR - ApplicationController's shared visitor limit must not count reports
  include RateLimited

  MAX_BYTES = 10.kilobytes
  MAX_VALUE_LENGTH = 200

  # Browsers send reports without a token, and nothing is changed.
  skip_forgery_protection

  throttle to: 30, within: 5.minutes, name: "csp-reports/ip"

  def create
    report = parse_report
    log_violation(report) if report && !from_browser_extension?(report)

    head :no_content
  end

  private

  def parse_report
    report = JSON.parse(request.body.read(MAX_BYTES).to_s)
    report = report["csp-report"] if report.is_a?(Hash)
    report if report.is_a?(Hash)
  rescue JSON::ParserError, EncodingError
    nil
  end

  def from_browser_extension?(report)
    report.values_at("source-file", "blocked-uri").any? { |url| url.to_s.match?(/\A[a-z-]+-extension:/) }
  end

  def log_violation(report)
    logger.warn(
      "[csp] violation directive=#{clean(report['violated-directive'])} blocked=#{clean(report['blocked-uri'])} " \
      "page=#{clean(report['document-uri'])} source=#{clean(report['source-file'])} line=#{report['line-number'].to_i}"
    )
  end

  # Without the query string, which can hold a password reset token.
  def clean(value)
    value.to_s.scrub.sub(/[?#].*/m, "").truncate(MAX_VALUE_LENGTH).inspect
  end
end
