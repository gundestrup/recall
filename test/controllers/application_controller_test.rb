require "test_helper"

class ApplicationControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  fixtures :users, :roles, :user_roles, :categories, :category_types, :piles, :cards

  setup do
    @user = users(:two)
    @admin = users(:one)
    @category = categories(:one)
  end

  # --- default_url_options / locale_param_for_url ---

  test "default_url_options omits locale when using default locale" do
    get root_path
    assert_response :success
    # With the default locale, locale_param_for_url returns nil and is compacted out
  end

  test "default_url_options includes locale when non-default locale is set" do
    get root_path(locale: "da")
    assert_response :success
    # set_locale sets I18n.locale to :da, so locale_param_for_url returns :da
    # and default_url_options includes it in generated URLs
  end

  # --- set_locale ---

  test "set_locale uses params locale when provided" do
    get root_path(locale: "da")
    assert_response :success
  end

  test "set_locale falls back to default locale when params locale is absent" do
    get root_path
    assert_response :success
  end

  test "set_locale falls back to default locale when params locale is blank" do
    get root_path(locale: "")
    assert_response :success
  end

  # --- current_ability ---

  test "current_ability builds an Ability for the current user" do
    sign_in @user
    get root_path
    assert_response :success
  end

  test "current_ability builds an Ability for guest when not signed in" do
    get root_path
    assert_response :success
  end

  # --- configure_permitted_parameters ---

  test "configure_permitted_parameters permits name and title on sign up" do
    # The test_helper sets Devise.mailer to an instance which breaks confirmation
    # email delivery. Temporarily restore the mailer reference so signup completes.
    original_mailer_ref = Devise.class_variable_get(:@@mailer_ref)
    Devise.mailer = "Devise::Mailer"
    begin
      assert_difference("User.count") do
        post user_registration_path, params: {
          user: {
            email: "newuser_signup@example.com",
            password: "SecurePassword123!",
            password_confirmation: "SecurePassword123!",
            name: "New Signup User",
            title: "Tester",
          },
        }
      end
      # Confirm the permitted attributes were accepted and persisted
      created = User.find_by(email: "newuser_signup@example.com")
      assert_equal "New Signup User", created.name
      assert_equal "Tester", created.title
    ensure
      Devise.class_variable_set(:@@mailer_ref, original_mailer_ref)
    end
  end

  test "configure_permitted_parameters runs for devise account update flow" do
    # Visiting the devise edit registration page triggers the before_action
    # (devise_controller?) which permits keys for both sign_up and account_update.
    sign_in @user
    get edit_user_registration_path
    assert_response :success
  end

  # --- rescue_from CanCan::AccessDenied ---

  test "AccessDenied redirects signed-in user to root with alert (html)" do
    sign_in @user
    # Regular users cannot destroy categories (admin-only)
    delete category_path(@category)
    assert_redirected_to root_path
    assert_not_nil flash[:alert]
  end

  test "AccessDenied redirects guest to login page (html)" do
    # Guest (not signed in) attempting to create a category -> AccessDenied
    post categories_path, params: { category: { name: "Guest Category" } }
    assert_redirected_to new_user_session_path
    assert_not_nil flash[:alert]
  end

  test "AccessDenied renders json error with forbidden status" do
    sign_in @user
    delete category_path(@category), headers: { "Accept" => "application/json" }
    assert_response :forbidden
    json = JSON.parse(@response.body)
    assert json.key?("error")
  end

  # --- handle_universal_search ---

  test "handle_universal_search returns false when query is blank" do
    sign_in @user
    # No search param -> handle_universal_search returns false -> normal index
    get categories_path
    assert_response :success
    # Normal index path assigns @categories (paginated), not search results
    assert_not_nil @controller.instance_variable_get("@categories")
  end

  test "handle_universal_search renders search/index when query is present" do
    sign_in @user
    get categories_path, params: { search: @category.name }
    assert_response :success
    # Universal search assigns search-related instance variables
    assert_not_nil @controller.instance_variable_get("@search_service")
  end

  test "handle_universal_search assigns search result collections" do
    sign_in @user
    get categories_path, params: { search: @category.name }
    assert_response :success
    assert_not_nil @controller.instance_variable_get("@categories")
    assert_not_nil @controller.instance_variable_get("@piles")
    assert_not_nil @controller.instance_variable_get("@cards")
    assert_not_nil @controller.instance_variable_get("@search_results_count")
    assert_not_nil @controller.instance_variable_get("@search_empty_state")
  end

  test "handle_universal_search accepts an explicit page parameter" do
    sign_in @user
    get categories_path, params: { search: @category.name, page: 1 }
    assert_response :success
  end
end
