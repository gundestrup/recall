require "test_helper"

class CoreFunctionalityTest < ActionDispatch::IntegrationTest
  fixtures :users, :categories, :piles, :cards, :category_types

  include SharedTestHelper

  def setup
    setup_authenticated_user
    setup_test_data
  end

  test "info pages are accessible" do
    get info_index_path
    assert_response :success

    get getting_started_info_index_path
    assert_response :success

    get learning_info_index_path
    assert_response :success

    get about_info_index_path
    assert_response :success

    get history_info_index_path
    assert_response :success

    get statistics_info_index_path
    assert_response :success
  end

  test "root path is accessible" do
    get root_path
    assert_response :success
  end

  test "categories index is accessible" do
    get categories_path
    assert_response :success
  end

  test "nested route generation works correctly" do
    # Test that nested routes generate correct URLs (using friendly_id slugs)
    assert_equal "/categories/#{@category.to_param}", category_path(@category)
    assert_equal "/categories/#{@category.to_param}/piles/#{@pile.to_param}", category_pile_path(@category, @pile)
    assert_equal "/categories/#{@category.to_param}/piles/#{@pile.to_param}/cards/#{@card.to_param}", category_pile_card_path(@category, @pile, @card)
  end

  test "search functionality basic test" do
    get root_path, params: { search: "Test" }
    assert_response :success
  end

  test "category model basic functionality" do
    assert_equal "Oto-, Rhino-, Laryngologi", @category.name
    assert @category.published?
    assert_includes @category.piles, @pile
  end

  test "pile model basic functionality" do
    assert_equal "Test Pile", @pile.name
    assert @pile.published?
    assert_equal @user, @pile.user
    assert_equal 1, @pile.cards.count
  end

  test "card model basic functionality" do
    assert_equal "Test Card", @card.head
    assert @card.front.present?
    assert @card.back.present?
    assert @card.published?
  end

  test "searchable concern works" do
    # Test that the searchable concern is working
    result = Category.search_by_name("Oto")
    assert_equal 1, result.count  # Should find 1 record with "Oto" in name
  end
end
