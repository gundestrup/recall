# frozen_string_literal: true

class Users::SessionsController < Devise::SessionsController
  include RateLimited

  throttle to: 5, within: 20.seconds, name: "logins/ip", only: :create
  throttle to: 5, within: 20.seconds, name: "logins/email", only: :create, by: -> { submitted_email }
end
