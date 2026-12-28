require "test_helper"

class SecurityTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  def setup
    @user = users(:one)
    @admin = users(:one)
    @admin.roles << roles(:admin) unless @admin.roles.include?(roles(:admin))
    @category = categories(:one)
    @pile = piles(:one)
    @card = cards(:one)
  end

  # CSRF Protection Tests
  test "a signed-in user's request without a CSRF token changes nothing" do
    sign_in @user
    ActionController::Base.allow_forgery_protection = true

    assert_no_difference -> { Pile.count } do
      post category_piles_path(@category), params: { pile: { name: "Test Pile" } }
    end

    assert_response :unprocessable_content
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  # SQL Injection Tests
  test "search text is never run as SQL" do
    [ "'; DROP TABLE users; --", "' OR '1'='1", "\" OR 1=1 --", "a* NEAR(b)" ].each do |text|
      assert_no_difference -> { User.count } do
        get search_index_path, params: { search: text }
      end

      assert_response :success, text
      assert_select "h3", { text: "No results found" }, "#{text} matched something"
    end
  end

  # XSS Protection Tests
  test "HTML in names and descriptions is shown as text" do
    sign_in @user
    script = "<script>alert('XSS')</script>"
    image = "<img src=x onerror=alert('XSS')>"

    assert_difference -> { Pile.count }, 1 do
      post category_piles_path(@category), params: { pile: { name: script, description: image, published: true } }
    end
    follow_redirect!

    assert_response :success
    assert_select "h1", text: script
    assert_not_includes response.body, script
    assert_not_includes response.body, image
  end

  # Authorization Tests
  test "guests and ordinary users are turned away from the admin pages" do
    paths = [ admin_root_path, admin_users_path, admin_maintenance_path, admin_maintenance_logs_path ]

    paths.each do |path|
      get path
      assert_redirected_to new_user_session_path, path
    end

    sign_in users(:two)
    paths.each do |path|
      get path
      assert_redirected_to root_path, path
    end
  end

  test "a user cannot change another user's pile" do
    sign_in users(:three)
    pile = users(:two).piles.find_by!(published: true)

    patch category_pile_path(pile.category, pile), params: { pile: { name: "Hacked Name" } }

    assert_redirected_to root_path
    assert_not_equal "Hacked Name", pile.reload.name
  end

  # Mass Assignment Protection
  test "a user cannot make themselves an admin through the account form" do
    user = users(:two)
    sign_in user

    patch user_registration_path, params: {
      user: { name: "New name", current_password: "password1234", admin: true, role_ids: [ roles(:admin).id ] },
    }

    user.reload
    assert_equal "New name", user.name # The form was accepted, so the other fields were really ignored.
    assert_not user.admin?
    assert_not_includes user.roles, roles(:admin)
  end

  # Session Security Tests
  test "should invalidate session after logout" do
    sign_in @user

    # Verify logged in
    get root_path
    assert_response :success

    # Logout
    delete destroy_user_session_path

    # Try to access protected resource
    get edit_category_pile_path(@category, @pile)

    # Should redirect to login
    assert_redirected_to new_user_session_path
  end

  # Password Security Tests
  test "should enforce password complexity" do
    post user_registration_path, params: {
      user: {
        email: "newuser@example.com",
        password: "123",
        password_confirmation: "123",
        name: "New User",
      },
    }

    # Should fail with weak password
    assert_response :unprocessable_content
  end

  test "password reset, confirmation and unlock do not reveal whether an email exists" do
    [ user_password_path, user_confirmation_path, user_unlock_path ].each do |path|
      post path, params: { user: { email: "missing@example.com" } }
      unknown_status = response.status
      unknown_flash = flash[:notice]
      unknown_location = response.location

      post path, params: { user: { email: @user.email } }

      assert_equal unknown_status, response.status, path
      assert_equal unknown_flash, flash[:notice], path
      assert_equal unknown_location, response.location, path
      assert_no_match(/not found/i, response.body, path)
    end
  end

  # Sensitive Data Exposure Tests
  test "an unknown address shows the error page, without details of the application" do
    get "/nonexistent-route-xyz"

    assert_response :not_found
    assert_select "h1", text: "Error 404"
    assert_no_match(/RoutingError|app\/controllers|\.rb:\d+/, response.body)
  end

  test "public pages and feeds never show an email address" do
    pile = users(:two).piles.find_by!(published: true)
    [ root_path, statistics_info_index_path, user_path(users(:two)), category_pile_path(pile.category, pile),
      feeds_path(format: :json), feeds_path(format: :rss) ].each do |path|
      get path

      assert_response :success, path
      User.pluck(:email).each { |email| assert_not_includes response.body, email, path }
    end
  end

  # Secure Headers Tests
  test "pages carry the security headers" do
    get root_path

    assert_equal "SAMEORIGIN", response.headers["X-Frame-Options"]
    assert_equal "nosniff", response.headers["X-Content-Type-Options"]
    assert_equal "strict-origin-when-cross-origin", response.headers["Referrer-Policy"]
    assert_includes response.headers["Content-Security-Policy-Report-Only"], "script-src"
  end
end
