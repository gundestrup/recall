require "application_system_test_case"

# Click-through tests for sign-in, sign-out, sign-up and account pages.
class AuthFlowTest < ApplicationSystemTestCase
  setup { @user = users(:two) }

  test "header Sign in link opens the form and a valid login shows the signed-in header" do
    visit root_path
    click_link "Sign in"
    assert_current_path new_user_session_path
    fill_in "Email", with: @user.email
    fill_in "Password", with: UiTestHelper::PASSWORD
    find("main form button[type=submit]").click

    assert_text @user.name
    assert_button "Sign out"
    assert_no_link "Sign up"
  end

  test "wrong password shows an error and stays signed out" do
    ui_sign_in(@user, password: "not-the-password", wait: false)
    assert_text(/invalid/i)
    assert_no_button "Sign out"
  end

  test "sign out returns to the guest header" do
    ui_sign_in(@user)
    ui_sign_out
    assert_link "Sign in"
    assert_no_button "Sign out"
  end

  test "sign up form creates an account that must be confirmed" do
    visit root_path
    click_link "Sign up"
    fill_in "Email", with: "new.student@example.com"
    fill_in "Name", with: "New Student"
    fill_in "Title", with: "Student"
    fill_in "Password", with: "a-long-secret-123", match: :first
    fill_in "Confirm password", with: "a-long-secret-123"
    find("main form button[type=submit]").click

    assert_text "A message with a confirmation link has been sent"
    assert User.exists?(email: "new.student@example.com")
  end

  test "sign up shows errors for mismatching passwords" do
    visit new_user_registration_path
    fill_in "Email", with: "mismatch@example.com"
    fill_in "Name", with: "Mismatch"
    fill_in "Title", with: "Student"
    fill_in "Password", with: "a-long-secret-123", match: :first
    fill_in "Confirm password", with: "something-else-456"
    find("main form button[type=submit]").click

    assert_text(/match|confirmation/i)
    assert_not User.exists?(email: "mismatch@example.com")
  end

  test "forgot password page accepts an email address" do
    visit new_user_session_path
    click_link "Forgot your password?"
    assert_current_path new_user_password_path
    fill_in "Email", with: @user.email
    find("main form button[type=submit]").click
    assert_text(/instructions|email/i)
  end

  test "signed-in user updates their name from the account page" do
    ui_sign_in(@user)
    click_link @user.name
    assert_current_path user_path(@user)
    find("a[aria-label='Edit profile']").click
    assert_current_path edit_user_registration_path
    fill_in "Name", with: "Renamed Student"
    fill_in "Current password", with: UiTestHelper::PASSWORD
    find("main form button[type=submit]", match: :first).click

    assert_text(/updated/i, wait: 15)
    assert_equal "Renamed Student", @user.reload.name
  end

  test "protected pages send guests to the login form" do
    visit edit_user_registration_path
    assert_current_path new_user_session_path
  end

  test "admin menu link only shows for admins" do
    ui_sign_in(@user)
    assert_no_link "Admin"
    ui_sign_out

    ui_sign_in(users(:one))
    assert_link "Admin"
    click_link "Admin"
    assert_current_path admin_root_path
  end

  test "main navigation links open their pages" do
    visit root_path
    { "Search" => search_index_path, "Categories" => categories_path,
      "Getting started" => getting_started_info_index_path, "Statistics" => statistics_info_index_path,
      "Learning" => learning_info_index_path }.each do |label, path|
      click_link label, match: :first
      assert_current_path path
    end
  end
end
