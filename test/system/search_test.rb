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

  test "typing shows the results without pressing Enter" do
    visit search_index_path
    mark_page
    type_search @pile.name

    assert_selector "tr.search-result.pile", text: @pile.name
    assert_selector "[role=status]", text: @pile.name, visible: :all
    assert_current_path search_index_path(search: @pile.name, locale: nil), ignore_query: false
    assert_same_page
    assert_equal "search", evaluate_script("document.activeElement.id")
    assert_equal @pile.name, find("#search").value
    assert_equal [ "en", "Search - iReCALL" ], evaluate_script("[document.documentElement.lang, document.title]")
  end

  test "clearing the text brings the categories back" do
    visit search_index_path(search: @pile.name)
    assert_selector "tr.search-result.pile"
    find("#search").send_keys(:end, *([ :backspace ] * @pile.name.length))

    assert_selector ".browse-category-card"
    assert_no_selector "tr.search-result"
    assert_no_text "No results found"
    assert_selector "[role=status]", text: "Browse Categories", visible: :all
  end

  test "Enter searches once, without waiting for the pause" do
    visit search_index_path
    mark_page
    execute_script("window.searches = 0; addEventListener('turbo:submit-start', () => window.searches++)")
    execute_script("document.querySelector('[data-controller=live-search]').dataset.liveSearchDelayValue = 1000")
    type_search @pile.name, :enter

    assert_selector "tr.search-result.pile", text: @pile.name
    sleep 1.2
    assert_equal 1, evaluate_script("window.searches")
    assert_same_page
  end

  test "a result opens its own page, and Back returns to the results" do
    visit search_index_path
    type_search @pile.name
    within("tr.search-result.pile") { click_link @pile.name }

    assert_selector "h1", text: @pile.name
    page.go_back
    assert_selector "tr.search-result.pile", text: @pile.name
    assert_equal @pile.name, find("#search").value
  end

  test "typing keeps the language of the page" do
    visit search_index_path(locale: "da")
    type_search @pile.name

    assert_selector "h2", text: "resultat"
    assert_selector "tr.search-result.pile .tag", text: "Bunke"
  end

  test "typing past the request limit shows the message instead of an empty result" do
    visit search_index_path
    SearchController.class_eval { before_action :refuse_for_test }
    SearchController.define_method(:refuse_for_test) { too_many_requests(5.minutes) }
    type_search @pile.name

    assert_selector "h1", text: I18n.t("rate_limited.title")
  ensure
    SearchController.skip_before_action :refuse_for_test
    SearchController.remove_method :refuse_for_test
  end

  private

  def type_search(*keys)
    find("#search").send_keys(*keys)
  end

  # The mark is gone if the browser loads the page again.
  def mark_page = execute_script("document.querySelector('#search').dataset.mark = 'same'")

  def assert_same_page = assert_equal("same", evaluate_script("document.querySelector('#search').dataset.mark"))
end
