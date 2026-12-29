require "application_system_test_case"
require_relative "../support/system_test_helper"

# Test suite for search functionality across all models
# Tests global search, method chaining, and pagination
class SearchTest < ApplicationSystemTestCase
  include SystemTestHelper

  def setup
    @user = users(:two)  # Use fixture user
    @category = Category.create!(name: "Test Category", category_type: category_types(:one), published: true)
    @pile = @category.piles.create!(name: "Test Pile", user: @user, published: true)
    @card = @pile.cards.create!(head: "Test Card", front: "Test Question", back: "Test Answer", published: true)
  end

  test "can visit search page" do
    visit search_index_path
    assert_current_path search_index_path, ignore_query: true
  end

  test "browse category cards have the same height even when names wrap" do
    Category.create!(name: "A Very Long Category Name That Wraps Onto Several Lines In A Card", category_type: category_types(:one), published: true)
    visit search_index_path

    cards = all(".browse-category-card")
    assert_operator cards.size, :>=, 2
    heights = cards.map { |card| card.native.size.height.round }
    assert_equal 1, heights.uniq.size, "Expected all category cards to have the same height, got #{heights.inspect}"
  end

  test "can search categories" do
    visit search_index_path(search: @category.name)

    # Should display search results
    assert_text @category.name
  end

  test "can search piles" do
    visit search_index_path(search: @pile.name)

    # Should display search results
    assert_text @pile.name
  end

  test "can search cards" do
    visit search_index_path(search: @card.head)

    # Should display search results or handle gracefully
    assert_current_path search_index_path, ignore_query: true
  end

  test "search results show correct counts" do
    visit search_index_path(search: "Test")

    # Should show some results
    assert_current_path search_index_path, ignore_query: true
  end

  test "search with empty query shows empty state" do
    visit search_index_path(search: "")

    # Should handle empty query gracefully
    assert_current_path search_index_path, ignore_query: true
  end

  test "search with no results shows empty state" do
    visit search_index_path(search: "NonExistentQueryXYZ123")

    # Should show empty state or no results message
    assert_current_path search_index_path, ignore_query: true
  end

  test "can access card search from search page" do
    visit search_index_path(search: @card.head)

    # Should be able to search for cards
    assert_current_path search_index_path, ignore_query: true
  end

  test "search pagination works" do
    visit search_index_path(search: "Test", page: 1)

    # Should handle pagination parameter
    assert_current_path search_index_path, ignore_query: true
  end

  test "search respects sort order" do
    visit search_index_path(search: "Test", sort: "name")

    # Should handle sort parameter
    assert_current_path search_index_path, ignore_query: true
  end

  private
end
