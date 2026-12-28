require "test_helper"

class AccountsControllerTest < ActionDispatch::IntegrationTest
  test "legacy account endpoints return not found" do
    %w[/accounts /accounts/account /accounts/login /accounts/signup /accounts/logout].each do |path|
      get path
      assert_response :not_found, path
    end
  end

  test "sign in is served by Devise" do
    get new_user_session_path

    assert_response :success
    assert_select "form[action='#{user_session_path}']"
  end
end
