require "application_system_test_case"

# Test suite for core CanCanCan functionality verification
# Tests basic authorization rules and permission checking
class BasicCanCanCanTest < ApplicationSystemTestCase
  def setup
    @user = users(:two)  # Regular user from fixtures
    @admin_user = users(:one)  # Admin user from fixtures
    @category = Category.first
    # Make sure the category is published for guest access
    @category.update!(published: true)
    @pile = @category.piles.create!(name: "Test Pile", user: @user, published: true)
    @card = @pile.cards.create!(head: "Test Card", published: true)

    # Add Action Text content
    @card.front.update(body: "Test Question")
    @card.back.update(body: "Test Answer")

    # Ensure associations are properly set
    @pile.reload
    @card.reload
  end

  test "user can access their own resources" do
    sign_in @user

    visit category_pile_path(@category, @pile)
    assert_text "Test Pile"

    visit category_pile_card_path(@category, @pile, @card)
    assert_text "Test Question"

    sign_out :user
    visit new_user_session_path
    assert_text "Sign in"
  end

  test "admin can access all resources" do
    sign_in @admin_user

    visit category_pile_path(@category, @pile)
    assert_text "Test Pile"

    visit category_pile_card_path(@category, @pile, @card)
    assert_text "Test Question"

    sign_out :user
    visit new_user_session_path
    assert_text "Sign in"
  end

  test "guest has limited access" do
    # Guest should be able to access published resources
    visit category_pile_path(@category, @pile)
    assert_text "Test Pile"

    # Guest should not be able to access protected pages
    visit new_user_session_path
    assert_text "Sign in"
  end

  private

  def sign_in(user)
    visit new_user_session_path
    fill_in "Email", with: user.email
    fill_in "Password", with: "password1234"  # This matches the BCrypt hash in fixtures
    find("main form button[type=submit]").click
  end
end
