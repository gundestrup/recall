require "application_system_test_case"

# A guest page is marked public for shared caches and carries no session cookie and no CSRF meta tag.
# These tests check that this does not break signing in from such a page, and that a visitor who signs in
# is not shown the signed-out copy afterwards. Forgery protection is off in the test environment, so it is
# switched on here: otherwise a missing token would go unnoticed.
class PublicCachingSystemTest < ApplicationSystemTestCase
  setup do
    @user = users(:two)
    @forgery_protection = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
  end

  teardown { ActionController::Base.allow_forgery_protection = @forgery_protection }

  test "a cached guest page has no CSRF meta tag" do
    visit categories_path

    assert_link "Sign in"
    assert_no_selector "meta[name=csrf-token]", visible: :all
  end

  test "signing in from a cached guest page works with token checks on" do
    visit categories_path
    click_link "Sign in"
    fill_in "Email", with: @user.email
    fill_in "Password", with: UiTestHelper::PASSWORD
    find("main form button[type=submit]").click

    assert_button "Sign out", wait: 15
    assert_no_link "Sign in"
  end

  test "going back to a cached page after signing in shows the signed-in header" do
    visit categories_path
    assert_link "Sign in"

    ui_sign_in(@user)
    visit categories_path

    assert_button "Sign out"
    assert_no_link "Sign in"
    assert_selector "meta[name=csrf-token]", visible: :all
  end

  test "the delete button in a cached row holds no token but works with token checks on" do
    category = Category.create!(name: "Cached", category_type: category_types(:one), published: true)
    pile = category.piles.create!(name: "Cached pile", user: @user, published: true)
    card = pile.cards.create!(head: "Cached card", front: "Q", back: "A", published: true)
    quick_sign_in(@user)
    visit category_pile_path(category, pile)

    row_form = "form[action='#{category_pile_card_path(category, pile, card)}']"
    assert_selector "#{row_form} button[type=submit]"
    assert_no_selector "#{row_form} input[name=authenticity_token]", visible: :all

    accept_confirm { find("#{row_form} button").click }
    assert_no_text "Cached card"
    assert_not Card.exists?(card.id)
  end

  test "signing out returns to a cached page with the guest header" do
    ui_sign_in(@user)
    ui_sign_out
    assert_link "Sign in", wait: 15

    visit categories_path
    assert_link "Sign in"
    assert_no_button "Sign out"
  end
end
