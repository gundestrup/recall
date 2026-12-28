require "application_system_test_case"

# Click-through test for a signed-in user's default language.
class LanguagePreferenceTest < ApplicationSystemTestCase
  setup { @user = users(:two) }

  test "user picks Dansk as their default language on the account page and it sticks" do
    quick_sign_in(@user)
    visit edit_user_registration_path
    assert_selector "html[lang=en]"
    assert_select_value "user_locale", ""

    select "Dansk", from: "user_locale"
    fill_in "user_current_password", with: UiTestHelper::PASSWORD
    find("main form button[type=submit]", match: :first).click

    assert_selector "html[lang=da]" # saved, and the redirect page is already Danish
    assert_equal "da", @user.reload.locale
    visit root_path
    assert_selector "html[lang=da]"
    assert_selector "footer button.language-switch-button", text: "Dansk"
  end

  test "user switches back to Automatic" do
    quick_sign_in(@user) # sign in while the page is still English
    @user.update_column(:locale, "da")
    visit edit_user_registration_path
    assert_selector "html[lang=da]"
    assert_select_value "user_locale", "da"

    find("#user_locale").find("option[value='']").select_option
    fill_in "user_current_password", with: UiTestHelper::PASSWORD
    find("main form button[type=submit]", match: :first).click

    assert_selector "html[lang=en]" # back to following the browser (English here)
    assert_nil @user.reload.locale
  end

  test "user changes the daily new-card limit on the account page" do
    quick_sign_in(@user)
    visit edit_user_registration_path

    fill_in "user_preference_cards_per_session", with: "7"
    within("form[action='#{user_preference_path}']") { click_button "Save" }

    assert_text "Learning settings were updated."
    assert_equal 7, @user.preference.reload.cards_per_session
  end

  test "user overrides the standard FSRS weights on the account page" do
    quick_sign_in(@user)
    visit edit_user_registration_path
    weights = FsrsScheduler::DEFAULT_WEIGHTS.dup
    weights[2] = 4.5

    assert_equal FsrsScheduler::DEFAULT_WEIGHTS.join(", "), find("#user_preference_fsrs_weights").value
    fill_in "user_preference_fsrs_weights", with: weights.join(", ")
    within("form[action='#{user_preference_path}']") { click_button "Save" }

    assert_text "Learning settings were updated."
    assert_equal weights, @user.preference.reload.fsrs_weights
  end

  test "choosing a language in the footer dropdown also saves it for a signed-in user" do
    quick_sign_in(@user)
    visit root_path
    find("footer button.language-switch-button").click
    within("footer .dropdown-menu") { click_link "Dansk" }

    assert_selector "html[lang=da]"
    assert_equal "da", @user.reload.locale
  end

  def assert_select_value(id, value)
    assert_equal value, find("##{id}").value
  end
end
