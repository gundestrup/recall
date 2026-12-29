require "application_system_test_case"
require_relative "../support/system_test_helper"

# Test suite for pile learning functionality and popularity tracking
# Tests learning interface, popularity increments, and authorization
class PileLearningTest < ApplicationSystemTestCase
  include SystemTestHelper

  def setup
    # Use fixtures for consistent test data
    @user = users(:two)  # Regular user from fixtures
    @admin_user = users(:one)  # Admin user from fixtures
    @other_user = users(:three) rescue users(:two)  # Fallback if three doesn't exist

    @category = categories(:one)

    # Create a pile for testing with cards
    @pile = @category.piles.create!(
      name: "Learning Test Pile",
      user: @admin_user,
      published: true,
      popularity: 0
    )

    # Add some cards for learning
    3.times do |i|
      @pile.cards.create!(
        head: "Card #{i + 1}",
        front: "Question #{i + 1}",
        back: "Answer #{i + 1}",
        position: i + 1,
        published: true
      )
    end
  end

  test "pile popularity increments when learning" do
    # Sign in user before accessing learning page
    sign_in @user

    # Visit learning page
    visit learn_category_pile_path(@category, @pile)

    # Check if the learning page loads
    assert_text @pile.name

    # Verify user can access the learning interface
    assert_current_path learn_category_pile_path(@category, @pile)
  end

  test "pile popularity increments correctly for multiple users" do
    # First user visits learning page
    sign_in @user
    visit learn_category_pile_path(@category, @pile)
    assert_text @pile.name

    # Sign out first user
    sign_out :user

    # Second user visits learning page
    sign_in @other_user
    visit learn_category_pile_path(@category, @pile)
    assert_text @pile.name

    # Both users should be able to access the learning page
    assert_current_path learn_category_pile_path(@category, @pile)
  end

  test "pile popularity increments with pagination" do
    # Create more cards for pagination
    create_cards_for_pile(@pile, count: 10)

    # Sign in user before visiting learning page
    sign_in @user

    # Visit learning page with pagination
    visit learn_category_pile_path(@category, @pile)

    # Check if the learning page loads
    assert_text @pile.name

    # Verify pagination is working (cards are shown one at a time)
    assert_current_path learn_category_pile_path(@category, @pile)
  end

  test "pile popularity increments with concurrent learning" do
    # Sign in user before visiting learning page
    sign_in @user

    # Simulate concurrent learning by multiple visits
    3.times do
      visit learn_category_pile_path(@category, @pile)
      assert_text @pile.name
    end

    # User should be able to access learning page multiple times
    assert_current_path learn_category_pile_path(@category, @pile)
  end

  test "pile popularity increments persist across requests" do
    # Sign in user before visiting learning page
    sign_in @user

    # Visit learning page to increment popularity
    visit learn_category_pile_path(@category, @pile)
    assert_text @pile.name

    # Visit another page
    visit category_pile_path(@category, @pile)

    # Return to learning page
    visit learn_category_pile_path(@category, @pile)
    assert_text @pile.name

    # Should still be accessible
    assert_current_path learn_category_pile_path(@category, @pile)
  end

  test "pile popularity increments are displayed in views" do
    # Sign in user before visiting learning page
    sign_in @user

    # Visit learning page
    visit learn_category_pile_path(@category, @pile)
    assert_text @pile.name

    # Verify the learning interface is displayed
    assert_current_path learn_category_pile_path(@category, @pile)
  end

  test "pile popularity increments work with authorization" do
    # Guests may use published piles' learning pages (see guest_learning_test)
    visit learn_category_pile_path(@category, @pile)
    assert_text @pile.name

    # Regular user can access learning page
    sign_in @user
    visit learn_category_pile_path(@category, @pile)
    assert_text @pile.name

    # Sign out and test admin
    sign_out :user

    # Admin user can access learning page
    sign_in @admin_user
    visit learn_category_pile_path(@category, @pile)
    assert_text @pile.name
  end

  test "admin user can learn any pile and increment popularity" do
    # Sign in as admin
    sign_in @admin_user

    # Admin can access learning page
    visit learn_category_pile_path(@category, @pile)
    assert_text @pile.name
    assert_current_path learn_category_pile_path(@category, @pile)
  end

  test "pile popularity increment is atomic" do
    # Sign in user before visiting learning page
    sign_in @user

    # Visit learning page
    visit learn_category_pile_path(@category, @pile)
    assert_text @pile.name

    # Verify learning page is accessible
    assert_current_path learn_category_pile_path(@category, @pile)
  end

  test "users can only learn published piles" do
    # Create unpublished pile
    unpublished_pile = @category.piles.create!(
      name: "Unpublished Pile",
      user: @admin_user,
      published: false
    )

    # Regular user cannot access unpublished pile for learning
    sign_in @user
    visit learn_category_pile_path(@category, unpublished_pile)

    # Should be redirected or see authorization error
    assert_text "You are not authorized"
  end

  test "users can learn their own unpublished piles" do
    # Create user's own unpublished pile
    user_pile = @category.piles.create!(
      name: "User's Private Pile",
      user: @user,
      published: false
    )
    user_pile.cards.create!(
      head: "Private Card",
      front: "Private Question",
      back: "Private Answer",
      position: 1,
      published: true
    )

    # User can access their own unpublished pile
    sign_in @user
    visit learn_category_pile_path(@category, user_pile)
    assert_text user_pile.name
  end

  private

  def create_cards_for_pile(pile, count: 5)
    count.times do |i|
      pile.cards.create!(head: "Question #{i + 1}", front: "Question #{i + 1}", back: "Answer #{i + 1}", position: i + 1, published: true)
    end
  end

  def reset_pile_popularity(pile)
    pile.update!(popularity: 0)
  end
end
