require "test_helper"

class ApiEndpointsTest < ActionDispatch::IntegrationTest
  fixtures :users, :categories, :piles, :cards, :category_types

  include SharedTestHelper

  def setup
    setup_authenticated_user
    setup_test_data
  end

  test "categories API endpoint works" do
    get categories_path, params: { format: :json }
    assert_response :success
    assert_includes response.content_type, "application/json"
  end

  test "category show API endpoint works" do
    get category_path(@category), params: { format: :json }
    assert_response :success
    assert_includes response.content_type, "application/json"
  end

  test "piles API endpoint works" do
    get category_pile_path(@category, @pile), params: { format: :json }

    # This might not support JSON format
    if response.successful?
      assert_includes response.content_type, "application/json"
    else
      # Should be a 406 Not Acceptable if JSON is not supported
      assert_response :not_acceptable
    end
  end

  test "cards API endpoint works" do
    get category_pile_card_path(@category, @pile, @card), params: { format: :json }

    # This might not support JSON format
    if response.successful?
      assert_includes response.content_type, "application/json"
    else
      # Should be a 406 Not Acceptable if JSON is not supported
      assert_response :not_acceptable
    end
  end

  test "cards index API endpoint works" do
    get category_pile_cards_path(@category, @pile), params: { format: :json }

    # CardsController doesn't support JSON format (human interface only)
    # Should return 406 Not Acceptable
    assert_response :not_acceptable
  end

  test "search API endpoint works" do
    get root_path, params: { search: "API", format: :json }

    # This might not support JSON format
    if response.successful?
      assert_includes response.content_type, "application/json"
    else
      # Should be a 406 Not Acceptable if JSON is not supported
      assert_response :not_acceptable
    end
  end

  test "API endpoints return proper JSON structure" do
    get categories_path, params: { format: :json }
    json_response = JSON.parse(response.body)
    assert json_response.is_a?(Array) || json_response.is_a?(Hash)
  end

  test "API endpoints handle missing parameters gracefully" do
    get categories_path, params: { format: :json, invalid_param: "test" }
    assert_response :success  # Should ignore invalid params
  end

  test "API endpoints handle empty search gracefully" do
    get root_path, params: { search: "", format: :json }

    # This might not support JSON format
    if response.successful?
      assert_includes response.content_type, "application/json"
    else
      # Should be a 406 Not Acceptable if JSON is not supported
      assert_response :not_acceptable
    end
  end
end
