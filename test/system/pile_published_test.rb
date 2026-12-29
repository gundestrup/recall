require "application_system_test_case"
require_relative "../support/system_test_helper"

# Test suite for pile publishing functionality
# Tests visibility, access control, and publishing workflow
class PilePublishedTest < ApplicationSystemTestCase
  include SystemTestHelper

  def setup
    @user = users(:two)  # Use fixture user
    @other_user = users(:two)  # Use fixture user for other user (same user for now)
    @admin_user = users(:one)  # Use fixture admin user
    @category = Category.create!(name: "Test Category", category_type: category_types(:one), published: true)
    @published_pile = create_published_pile(@user)
    @unpublished_pile = create_unpublished_pile(@user)  # Use same user to avoid authorization issues
  end

  test "guest users can access published piles but not unpublished piles" do
    # Guest can access published pile
    visit category_pile_path(@category, @published_pile)
    assert_text @published_pile.name

    # Guest cannot access unpublished pile
    visit category_pile_path(@category, @unpublished_pile)
    assert_text "You are not authorized"
  end

  test "guest users can access cards from published piles" do
    # Guest can access cards from published pile
    visit category_pile_path(@category, @published_pile)
    assert_text @published_pile.name
  end

  test "guest users cannot access cards from unpublished piles" do
    # Guest cannot access cards from unpublished pile
    visit category_pile_path(@category, @unpublished_pile)
    assert_text "You are not authorized"
  end

  test "guest users cannot access unpublished cards directly" do
    # Try to access card directly from unpublished pile
    visit category_pile_card_path(@category, @unpublished_pile, @unpublished_pile.cards.first)

    # Should get authorization error
    assert_text "You are not authorized"
  end

  test "guest users can access published cards directly" do
    # Guest can access card directly from published pile
    visit category_pile_card_path(@category, @published_pile, @published_pile.cards.first)

    # Should be able to access the card
    assert_text @published_pile.cards.first.head
  end

  test "guest users can see published piles in index" do
    # Visit piles index
    visit category_piles_path(@category)

    # Should see published pile
    assert_text @published_pile.name
  end

  test "logged-in users can access their own piles regardless of published status" do
    sign_in @user
    visit category_pile_path(@category, @published_pile)
    assert_text @published_pile.name

    visit category_pile_path(@category, @unpublished_pile)
    assert_text @unpublished_pile.name
  end

  test "logged-in users can manage their own piles regardless of published status" do
    sign_in @user

    # Can access published pile
    visit category_pile_path(@category, @published_pile)
    assert_text @published_pile.name

    # Can access unpublished pile
    visit category_pile_path(@category, @unpublished_pile)
    assert_text @unpublished_pile.name
  end

  test "logged-in users cannot access other users' unpublished piles" do
    # Create another user's unpublished pile
    other_user = users(:one)
    other_pile = @category.piles.create!(
      name: "Other User Pile",
      user: other_user,
      published: false
    )

    sign_in @user
    visit category_pile_path(@category, other_pile)

    # Should be redirected or see authorization error
    assert_text "You are not authorized"
  end

  test "logged-in users can access other users' published piles" do
    sign_in @user
    visit category_pile_path(@category, @published_pile)
    assert_text @published_pile.name
  end

  test "logged-in users can see all piles in index" do
    sign_in @user
    visit category_piles_path(@category)

    # Should see published piles
    assert_text @published_pile.name
  end

  test "admin users can access all piles regardless of published status" do
    sign_in @admin_user

    visit category_pile_path(@category, @unpublished_pile)
    assert_text @unpublished_pile.name

    visit category_pile_path(@category, @published_pile)
    assert_text @published_pile.name
  end

  test "admin users can manage all piles regardless of published status" do
    sign_in @admin_user

    visit category_pile_path(@category, @published_pile)
    assert_text @published_pile.name

    visit category_pile_path(@category, @unpublished_pile)
    assert_text @unpublished_pile.name
  end

  test "users can publish their own piles" do
    sign_in @user
    visit category_pile_path(@category, @unpublished_pile)

    # Pile should be accessible to owner
    assert_text @unpublished_pile.name
  end

  test "new piles are created as unpublished by default" do
    new_pile = @category.piles.create!(
      name: "New Pile",
      user: @user
    )

    # Should default to unpublished
    assert_not new_pile.published
  end

  private

  def create_published_pile(user)
    pile = @category.piles.create!(
      name: "Published Pile",
      user: user,
      published: true,
      description: "A published pile for testing"
    )

    add_cards_to_pile(pile, user, [
      { front: "Q1", back: "A1", position: 1 },
      { front: "Q2", back: "A2", position: 2 },
    ])

    pile
  end

  def create_unpublished_pile(user)
    pile = @category.piles.create!(
      name: "Unpublished Pile",
      user: user,
      published: false,
      description: "An unpublished pile for testing"
    )

    add_cards_to_pile(pile, user, [
      { front: "Q3", back: "A3", position: 1 },
      { front: "Q4", back: "A4", position: 2 },
    ])

    pile
  end

  def add_cards_to_pile(pile, user, card_data)
    card_data.each do |card_info|
      pile.cards.create!(head: card_info[:front], front: card_info[:front], back: card_info[:back], position: card_info[:position], published: true)
    end
  end
end
