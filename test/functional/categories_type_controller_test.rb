require "test_helper"

class CategoriesTypeControllerTest < ActionDispatch::IntegrationTest
  test "legacy category type path is no longer routed" do
    assert_equal "/category_types", category_types_path
    get "/categories_type"
    assert_response :not_found
  end
end
