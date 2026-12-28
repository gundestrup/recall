# frozen_string_literal: true

require "test_helper"

class AccountPageTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  test "the account page says what it is for" do
    sign_in users(:two)

    { en: "Edit account", da: "Rediger konto" }.each do |locale, heading|
      get edit_user_registration_path(locale: locale)
      assert_select "h1", text: heading
    end
  end

  test "helper methods are not controller actions" do
    assert_empty Admin::AdminController.action_methods & AdminHelper.instance_methods.map(&:to_s)
  end
end
