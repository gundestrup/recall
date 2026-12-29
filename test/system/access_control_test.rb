require "application_system_test_case"
require_relative "../support/system_test_helper"

# Test suite for permission-based access for guests, users, and admins
# Tests access control across different user roles and resource types
class AccessControlTest < ApplicationSystemTestCase
  include SystemTestHelper

  def setup
    @user = create_user
    @admin_user = create_admin_user
    @category = Category.create!(name: "Test Category", category_type: category_types(:one), published: true)
    @pile = @category.piles.create!(name: "Test Pile", user: @user, published: true)
    @card = @pile.cards.create!(head: "Test Card", front: "Test Question", back: "Test Answer", published: true)
  end

  test "guest can access public pages" do
    # Info pages
    visit info_index_path
    assert_text "Most Popular Piles"

    visit getting_started_info_index_path
    assert_text "Getting Started"

    # Categories index
    visit categories_path
    assert_text "Categories"

    # Published piles and cards
    visit category_pile_path(@category, @pile)
    assert_text @pile.name

    visit category_pile_card_path(@category, @pile, @card)
    assert_text @card.head
  end

  test "guest cannot access protected pages" do
    # Try to access protected pages as guest
    visit new_user_session_path
    assert_text "Sign in"

    visit new_user_registration_path
    assert_text "Sign up"

    # Try to access admin-only pages
    visit admin_root_path
    verify_access_denied

    # Try to access user-only pages
    visit edit_user_registration_path
    assert_current_path new_user_session_path

    # Should still be able to access public pages
    visit info_index_path
    assert_text "Most Popular Piles"
  end

  test "regular user can access their own resources" do
    sign_in @user

    # Can access their own pile
    visit category_pile_path(@category, @pile)
    assert_text @pile.name

    # Can access their own card
    visit category_pile_card_path(@category, @pile, @card)
    assert_text @card.head

    # Can access categories
    visit categories_path
    assert_text "Categories"

    # Can access info pages
    visit info_index_path
    assert_text "Most Popular Piles"
  end

  test "regular user cannot access admin features" do
    sign_in @user

    # Try to access admin-only pages
    visit admin_root_path
    verify_access_denied

    # Try to create admin-only resources
    visit categories_path
    # Look for "New Category" button - should not be visible to regular users
    assert_no_text "New Category"

    # Should still be able to access their own resources
    visit category_pile_path(@category, @pile)
    assert_text @pile.name
  end

  test "admin user can access all features" do
    sign_in @admin_user

    # Can access all pages
    visit categories_path
    assert_text "Categories"

    visit category_pile_path(@category, @pile)
    assert_text @pile.name

    visit category_pile_card_path(@category, @pile, @card)
    assert_text @card.head

    # Can access info pages
    visit info_index_path
    assert_text "Most Popular Piles"

    # Admin should be able to create resources
    visit categories_path
    assert_text "New Category"
  end

  test "user cannot access other user's private resources" do
    other_user = users(:three)
    other_pile = @category.piles.create!(name: "Other Pile", user: other_user, published: false)
    other_card = other_pile.cards.create!(head: "Other Card", front: "Other Question", back: "Other Answer", published: false)

    sign_in @user

    [ category_pile_path(@category, other_pile), category_pile_card_path(@category, other_pile, other_card) ].each do |path|
      visit path
      verify_access_denied
      assert_no_text(/Other (Pile|Card)/)
    end

    # Should still be able to access their own resources
    visit category_pile_path(@category, @pile)
    assert_text @pile.name
  end

  test "user can access public resources" do
    # Create another user and their public resources
    other_user = create_user(email: "other@example.com", password: "password1234", name: "Other User")
    other_category = Category.create!(name: "Other Category", category_type: category_types(:one), published: true)
    other_pile = other_category.piles.create!(name: "Other Pile", user: other_user, published: true)
    other_card = other_pile.cards.create!(head: "Other Card", front: "Other Question", back: "Other Answer", published: true)

    sign_in @user

    # Should be able to access other user's public resources
    visit category_path(other_category)
    assert_text other_category.name

    visit category_pile_path(other_category, other_pile)
    assert_text other_pile.name

    visit category_pile_card_path(other_category, other_pile, other_card)
    assert_text other_card.head

    # Should also be able to access their own resources
    visit category_pile_path(@category, @pile)
    assert_text @pile.name
  end

  private

  def verify_access_denied
    assert_text "You are not authorized"
  end

  def verify_access_granted
    assert_no_text "You are not authorized"
  end
end
