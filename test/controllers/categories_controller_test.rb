require "test_helper"

class CategoriesControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  fixtures :users, :roles, :user_roles, :categories, :piles, :cards, :category_types

  include SharedTestHelper

  def setup
    setup_authenticated_user
    setup_test_data
    setup_private_data
  end

  # Authentication and index tests
  test "should allow authenticated users to access index" do
    sign_in @user

    get categories_path

    assert_response :success
    assert_includes response.body, "Categories"
    assert_includes response.body, @category.name
  end

  test "should allow admin users to access index" do
    sign_in @admin

    get categories_path

    assert_response :success
    assert_includes response.body, "Categories"
  end

  test "should show published categories for regular user" do
    sign_in @user

    get categories_path

    assert_response :success
    assert_includes response.body, @category.name
    assert_not_includes response.body, @private_category.name
  end

  test "should show all categories for admin user" do
    sign_in @admin

    get categories_path

    assert_response :success
    assert_includes response.body, @category.name
    assert_includes response.body, @private_category.name
  end

  test "should handle pagination in index" do
    sign_in @user

    get categories_path, params: { page: 2 }

    assert_response :success
    assert_includes response.body, "Categories"
  end

  test "should handle search in index" do
    sign_in @user

    get categories_path, params: { search: @category.name }

    assert_response :success
    assert_includes response.body, @category.name
  end

  test "should respond to JSON in index" do
    sign_in @user

    get categories_path, as: :json

    assert_response :success
    assert_equal "application/json", response.media_type
    assert_includes response.parsed_body.map { |category| category["name"] }, @category.name
  end

  # Show action tests
  test "should show published category to regular user" do
    sign_in @user

    get category_path(@category)

    assert_response :success
    assert_includes response.body, "Category: #{@category.name}"
    assert_includes response.body, @pile.name
  end

  test "category page shows icons for the category and each pile row" do
    get category_path(@category)

    assert_response :success
    assert_select "h1 svg.lucide-tags"
    assert_select "tr#pile_#{@pile.id} svg.lucide-layers"
    assert_select "tr#pile_#{@pile.id} svg.lucide-circle-user"
    assert_select "tr#pile_#{@pile.id} svg.lucide-sticky-note"
    assert_select "tr#pile_#{@pile.id} svg.lucide-graduation-cap"
  end

  test "category page is translated to Danish" do
    get category_path(@category, locale: "da")

    assert_response :success
    assert_select "h1", text: @category.name
    assert_select "h2", text: "Bunker"
    assert_select "th", text: "Navn"
    assert_select "th", text: "Oprettet af"
  end

  test "category index buttons are translated and have icons" do
    sign_in @admin

    get categories_path(locale: "da")

    assert_response :success
    assert_select "a.button svg.lucide-square-plus"
    assert_select "button.button svg.lucide-search"
    assert_select "a.button", text: "Ny kategori"
  end

  test "should show any category to admin user" do
    sign_in @admin

    get category_path(@private_category)

    assert_response :success
    assert_includes response.body, "Category: #{@private_category.name}"
    assert_includes response.body, @private_pile.name
  end

  test "should not show private category to regular user" do
    sign_in @user

    get category_path(@private_category)

    assert_redirected_to root_path
  end

  test "should respond to JSON in show with piles and cards" do
    sign_in @user

    get category_path(@category), as: :json

    assert_response :success
    assert_equal "application/json", response.media_type
    json_response = response.parsed_body
    assert_equal @category.name, json_response["name"]
    assert json_response.key?("piles")
    assert json_response["piles"].first.key?("cards")
  end

  test "should exclude sensitive fields from show JSON response" do
    sign_in @user

    get category_path(@category), as: :json

    assert_response :success
    json_response = response.parsed_body
    %w[user_id created_at updated_at].each do |field|
      assert_not json_response.key?(field)
    end
    json_response["piles"].each do |pile|
      %w[user_id created_at updated_at].each do |field|
        assert_not pile.key?(field)
      end
    end
  end

  # New and create action tests
  test "should show new category form to admin" do
    sign_in @admin

    get new_category_path

    assert_response :success
    assert_includes response.body, "New Category"
    assert_includes response.body, 'name="category[name]"'
  end

  test "should not show new category form to unauthorized user" do
    sign_in @user

    get new_category_path

    assert_redirected_to root_path
  end

  test "should create category with valid parameters as admin" do
    sign_in @admin

    assert_difference("Category.count") do
      post categories_path, params: { category: { name: "New Category", category_type_id: category_types(:one).id } }
    end

    assert_redirected_to categories_path
    assert_equal "Category was successfully created.", flash[:notice]
    assert_equal category_types(:one), Category.find_by!(name: "New Category").category_type
  end

  test "should create category and associate with pile" do
    sign_in @admin

    assert_difference("Category.count") do
      post categories_path, params: {
        category: { name: "New Category", category_type_id: category_types(:one).id },
        pile_id: @pile.id,
      }
    end

    created_category = Category.find_by!(name: "New Category")
    assert_redirected_to category_pile_path(created_category, @pile)
    assert_equal "Category was successfully added to pile.", flash[:notice]
    assert_includes created_category.piles, @pile
  end

  test "should not create category with invalid parameters" do
    sign_in @admin

    assert_no_difference("Category.count") do
      post categories_path, params: { category: { name: "" } }
    end

    assert_response :unprocessable_content
    assert_includes response.body, "Category could not be created."
    assert_includes response.body, "New Category"
  end

  test "should not create category as regular user" do
    sign_in @user

    assert_no_difference("Category.count") do
      post categories_path, params: { category: { name: "New Category" } }
    end

    assert_redirected_to root_path
  end

  # Update action tests
  test "should update category with valid parameters as admin" do
    sign_in @admin

    patch category_path(@category), params: { category: { name: "Updated Category" } }

    assert_redirected_to category_path(@category)
    assert_equal "Category was successfully updated.", flash[:notice]
    assert_equal "Updated Category", @category.reload.name
  end

  test "should not update category with invalid parameters" do
    sign_in @admin

    patch category_path(@category), params: { category: { name: "" } }

    assert_response :unprocessable_content
    assert_includes response.body, "Category could not be updated."
    assert_equal categories(:one).name, @category.reload.name
  end

  test "should not update category as regular user" do
    sign_in @user

    patch category_path(@category), params: { category: { name: "Updated Category" } }

    assert_redirected_to root_path
    assert_not_equal "Updated Category", @category.reload.name
  end

  # Destroy action tests
  test "should destroy category as admin" do
    sign_in @admin

    assert_difference("Category.count", -1) do
      delete category_path(@category)
    end

    assert_redirected_to categories_path
    assert_equal "Category deleted.", flash[:notice]
    assert_raises(ActiveRecord::RecordNotFound) { @category.reload }
  end

  test "should not destroy category as regular user" do
    sign_in @user

    assert_no_difference("Category.count") do
      delete category_path(@category)
    end

    assert_redirected_to root_path
    assert Category.exists?(@category.id)
  end

  # Publishing and authorization tests
  test "should toggle category publish status as admin" do
    sign_in @admin
    original_published = @category.published

    patch toggle_publish_category_path(@category)

    assert_redirected_to category_path(@category)
    assert_not_equal original_published, @category.reload.published
  end

  test "should not toggle category publish status as regular user" do
    sign_in @user

    patch toggle_publish_category_path(@category)

    assert_redirected_to root_path
    assert_equal true, @category.reload.published
  end

  test "should handle non-existent category" do
    sign_in @admin

    get category_path(id: 99999)

    assert_response :not_found
  end

  # Nested-pile branch coverage
  test "should set pile when indexing categories in a pile context" do
    sign_in @admin

    get categories_path, params: { pile_id: @pile.id }

    assert_response :success
    assert_includes response.body, "Categories"
  end

  test "should create category with a missing pile parameter without associating it" do
    sign_in @admin

    assert_no_difference("Category.count") do
      post categories_path, params: {
        category: { name: "Unassociated Category", category_type_id: category_types(:one).id },
        pile_id: "missing-pile",
      }
    end

    assert_response :not_found
    assert_nil Category.find_by(name: "Unassociated Category")
  end

  test "index delegates to universal search when search param is present" do
    sign_in @user

    get categories_path, params: { search: @category.name }

    assert_response :success
  end

  test "toggle_publish on a category redirects to the category" do
    sign_in @admin

    patch toggle_publish_category_path(@category)

    assert_redirected_to category_path(@category)
  end
end
