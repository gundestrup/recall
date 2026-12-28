# frozen_string_literal: true

# Every request sends an email to the address in the form, so it has the same limit as a password reset.
class Users::UnlocksController < Devise::UnlocksController
  include RateLimited

  throttle to: 3, within: 1.hour, name: "unlocks/ip", only: :create
  # A flood from many addresses must not run up the mail bill.
  throttle to: 100, within: 1.day, name: "unlocks/site", only: :create, by: -> { "everyone" }
end
