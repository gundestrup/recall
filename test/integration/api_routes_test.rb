require "test_helper"

class ApiRoutesTest < ActionDispatch::IntegrationTest
  fixtures :users, :categories, :piles, :cards, :category_types

  include SharedTestHelper

  def setup
    setup_authenticated_user
    setup_test_data
  end

  test "info routes are accessible" do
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

  test "nested route generation works" do
    # Test that nested routes generate correct URLs (using friendly_id slugs)
    assert_equal "/categories/#{@category.to_param}", category_path(@category)
    assert_equal "/categories/#{@category.to_param}/piles/#{@pile.to_param}", category_pile_path(@category, @pile)
    assert_equal "/categories/#{@category.to_param}/piles/#{@pile.to_param}/cards/#{@card.to_param}", category_pile_card_path(@category, @pile, @card)
  end

  test "search functionality basic test" do
    get root_path, params: { search: "Test" }
    assert_response :success
  end
end
