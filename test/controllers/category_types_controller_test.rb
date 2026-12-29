require "test_helper"

class CategoryTypesControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  def setup
    @admin = users(:one)
    @admin.roles << roles(:admin) unless @admin.roles.include?(roles(:admin))
    @category_type = category_types(:one)
  end

  test "index renders category types and admin actions" do
    sign_in @admin

    get category_types_path

    assert_response :success
    assert_includes response.body, "Category Types"
    assert_includes response.body, @category_type.name
    assert_includes response.body, "New Category Type"
    assert_includes response.body, new_category_type_path
  end

  test "admin publishes and unpublishes from the index" do
    sign_in @admin
    before = @category_type.published?

    get category_types_path
    assert_select "form[action='#{toggle_publish_category_type_path(@category_type)}']"

    patch toggle_publish_category_type_path(@category_type), as: :turbo_stream
    assert_response :success
    assert_equal !before, @category_type.reload.published?
    assert_includes response.body, "categorytype_#{@category_type.id}_publish_toggle"

    patch toggle_publish_category_type_path(@category_type)
    assert_redirected_to category_types_path
    assert_equal before, @category_type.reload.published?
  end

  test "other users cannot publish a category type" do
    sign_in users(:two)

    assert_no_changes -> { @category_type.reload.published? } do
      patch toggle_publish_category_type_path(@category_type)
    end
  end

  test "index routes search requests to universal search" do
    sign_in @admin

    get category_types_path, params: { search: @category_type.name }

    assert_response :success
    assert_includes response.body, "Search"
    assert_includes response.body, "Search for categories, piles, or cards..."
  end

  test "index renders the requested page" do
    sign_in @admin

    get category_types_path, params: { page: 2 }

    assert_response :success
    assert_includes response.body, "Category Types"
  end

  test "show renders the category type details" do
    sign_in @admin

    get category_type_path(@category_type)

    assert_response :success
    assert_includes response.body, @category_type.name
    assert_includes response.body, "Categories Count"
    assert_includes response.body, "Back to Category Types"
  end

  test "new renders an admin form" do
    sign_in @admin

    get new_category_type_path

    assert_response :success
    assert_includes response.body, "New Category Type"
    assert_includes response.body, 'name="category_type[name]"'
    assert_includes response.body, 'name="category_type[published]"'
  end

  test "create persists a category type and redirects with a notice" do
    sign_in @admin
    name = "New Category Type"

    assert_difference("CategoryType.count", 1) do
      post category_types_path, params: { category_type: { name: name } }
    end

    created_category_type = CategoryType.find_by!(name: name)
    assert_equal name, created_category_type.name
    assert_redirected_to category_types_path
    assert_equal "Category type was successfully created.", flash[:notice]
  end

  test "create renders the form with validation errors" do
    sign_in @admin

    assert_no_difference("CategoryType.count") do
      post category_types_path, params: { category_type: { name: "" } }
    end

    assert_response :unprocessable_content
    assert_includes response.body, "New Category Type"
    assert_includes response.body, "Name can&#39;t be blank"
    assert_includes response.body, 'name="category_type[name]"'
  end

  test "edit renders the category type form" do
    sign_in @admin

    get edit_category_type_path(@category_type)

    assert_response :success
    assert_includes response.body, "Editing Category Type"
    assert_includes response.body, 'name="category_type[name]"'
    assert_includes response.body, @category_type.name
  end

  test "update persists changes and redirects with a notice" do
    sign_in @admin

    patch category_type_path(@category_type), params: {
      category_type: { name: "Updated Type" },
    }

    assert_equal "Updated Type", @category_type.reload.name
    assert_redirected_to category_types_path
    assert_equal "Category type was successfully updated.", flash[:notice]
  end

  test "update renders the form with validation errors and does not persist" do
    sign_in @admin
    original_name = @category_type.name

    patch category_type_path(@category_type), params: { category_type: { name: "" } }

    assert_response :unprocessable_content
    assert_includes response.body, "Editing Category Type"
    assert_includes response.body, "Name can&#39;t be blank"
    assert_equal original_name, @category_type.reload.name
  end

  test "destroy removes the category type and redirects with a notice" do
    sign_in @admin
    id = @category_type.id

    assert_difference("CategoryType.count", -1) do
      delete category_type_path(@category_type)
    end

    assert_not CategoryType.exists?(id)
    assert_redirected_to category_types_path
    assert_equal "Category type was successfully destroyed.", flash[:notice]
  end

  test "requires authentication for the index" do
    get category_types_path

    assert_redirected_to new_user_session_path
  end

  test "redirects unauthorized users without changing category types" do
    user = users(:two)
    sign_in user
    original_name = @category_type.name

    assert_no_difference("CategoryType.count") do
      post category_types_path, params: { category_type: { name: "Unauthorized Type" } }
    end

    assert_redirected_to root_path
    assert_equal original_name, @category_type.reload.name
  end

  test "redirects unauthorized updates without changing the category type" do
    user = users(:two)
    sign_in user

    patch category_type_path(@category_type), params: {
      category_type: { name: "Unauthorized Update" },
    }

    assert_redirected_to root_path
    assert_not_equal "Unauthorized Update", @category_type.reload.name
  end

  test "redirects unauthorized destroys without deleting the category type" do
    user = users(:two)
    sign_in user

    assert_no_difference("CategoryType.count") do
      delete category_type_path(@category_type)
    end

    assert_redirected_to root_path
    assert CategoryType.exists?(@category_type.id)
  end

  test "returns a JSON forbidden response for unauthorized access" do
    sign_in users(:two)

    get category_types_path, as: :json

    assert_response :forbidden
    assert_equal "application/json", response.media_type
    assert_includes response.parsed_body["error"], "not authorized"
  end

  test "returns not found for a missing category type" do
    sign_in @admin

    get category_type_path(SecureRandom.uuid)

    assert_response :not_found
  end
end
