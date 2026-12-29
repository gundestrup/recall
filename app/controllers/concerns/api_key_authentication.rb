# frozen_string_literal: true

# For a controller that serves programs. Nothing includes it yet, so no API is open. A controller that does takes
# the key from "Authorization: Bearer <key>" and allows reading only:
#
#   include ApiKeyAuthentication
#   before_action :authenticate_api_key!
module ApiKeyAuthentication
  extend ActiveSupport::Concern

  private

  attr_reader :current_api_key

  def authenticate_api_key!
    @current_api_key = ApiKey.authenticate(request.authorization.to_s[/\ABearer (\S+)\z/, 1])

    return head :unauthorized, "WWW-Authenticate" => "Bearer" unless current_api_key

    head :forbidden unless request.get? || request.head?
  end
end
