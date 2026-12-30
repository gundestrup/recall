require "test_helper"

class Admin::UsersControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  fixtures :users, :roles, :user_roles

  setup do
    @admin = users(:one)
    @user = users(:two)
    @admin.roles << roles(:admin) unless @admin.roles.include?(roles(:admin))
    @user.roles << roles(:user) unless @user.roles.include?(roles(:user))
    sign_in @admin
  end

  test "admin can view the user index and destructive controls exclude the current admin" do
    get admin_users_path

    assert_response :success
    assert_select "h1", "User Management"
    assert_select "tr#user_row_#{@user.id}", /#{Regexp.escape(@user.email)}/
    assert_select "tr#user_row_#{@admin.id} form[action='#{toggle_admin_admin_user_path(@admin)}']", count: 0
    assert_select "tr#user_row_#{@admin.id} form[action='#{admin_user_path(@admin)}']", count: 0
    assert_select "tr#user_row_#{@user.id} form[action='#{toggle_admin_admin_user_path(@user)}'] input[name='_method'][value='patch']", count: 1
  end

  test "admin user management is translated to Danish" do
    get admin_users_path(locale: "da")

    assert_response :success
    assert_select "h1", text: "Brugeradministration"
    assert_select "th", text: "Administratorstatus"
    assert_select "button.button svg.lucide-search"
    assert_no_match(/translation missing/, response.body)
  end

  test "admin can filter users by email or name through the index route" do
    get admin_users_path, params: { search: @user.name }

    assert_response :success
    assert_select "tr#user_row_#{@user.id}", count: 1
    assert_select "tr#user_row_#{@admin.id}", count: 0
    assert_select "body", /Found 1 users matching/
  end

  test "admin search takes underscore and percent literally" do
    @user.update_columns(name: "under_score 50% sure")
    users(:three).update_columns(name: "underXscore 500 sure")

    [ "under_score", "50%" ].each do |term|
      get admin_users_path, params: { search: term }

      assert_response :success
      assert_select "tr#user_row_#{@user.id}", { count: 1 }, "#{term} should find the literal text"
      assert_select "tr#user_row_#{users(:three).id}", { count: 0 }, "#{term} must not act as a wildcard"
    end
  end

  test "index sorts by a whitelisted column and toggles direction" do
    @admin.update!(created_at: 10.days.ago)
    users(:three).update!(created_at: 1.day.ago)

    get admin_users_path, params: { sort: "created", direction: "desc" }

    assert_response :success
    last = response.body.index("user_row_#{users(:three).id}")
    first = response.body.index("user_row_#{@admin.id}")
    assert last < first, "newest user should come first in desc created order"

    get admin_users_path, params: { sort: "created", direction: "asc" }

    assert_response :success
    assert response.body.index("user_row_#{@admin.id}") < response.body.index("user_row_#{users(:three).id}")
  end

  test "index ignores a sort key outside the whitelist" do
    get admin_users_path, params: { sort: "encrypted_password; DROP TABLE users", direction: "desc" }

    assert_response :success
    assert_select "tr#user_row_#{@user.id}"
  end

  test "index marks confirmed users as activated and unconfirmed users as not activated" do
    @user.update!(confirmed_at: nil)

    get admin_users_path

    assert_response :success
    assert_select "tr#user_row_#{@admin.id} .tag", text: "Activated"
    assert_select "tr#user_row_#{@user.id} .tag", text: "Not activated"
  end

  test "regular user cannot access user management routes" do
    sign_out @admin
    sign_in @user

    get admin_users_path

    assert_redirected_to root_path
    assert_match "not authorized", flash[:alert]
  end

  test "guest is redirected to login when accessing user management" do
    sign_out @admin

    get admin_users_path

    assert_redirected_to new_user_session_path
    assert_match "not authorized", flash[:alert]
  end

  test "admin promotes a regular user and persists the admin role" do
    patch toggle_admin_admin_user_path(@user)

    assert_redirected_to admin_users_path
    assert_equal "User #{@user.email} was made admin", flash[:notice]
    assert @user.reload.admin?
    assert @user.has_role?("admin")
  end

  test "admin removes an admin role through the toggle route" do
    @user.update!(admin: true)
    @user.roles << roles(:admin) unless @user.roles.include?(roles(:admin))

    patch toggle_admin_admin_user_path(@user)

    assert_redirected_to admin_users_path
    assert_equal "User #{@user.email} was removed from admin", flash[:notice]
    assert_not @user.reload.admin?
    assert_not @user.has_role?("admin")
  end

  test "toggle admin returns the rendered turbo stream response" do
    patch toggle_admin_admin_user_path(@user), headers: { "Accept" => "text/vnd.turbo-stream.html" }

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, "user_row_#{@user.id}"
    assert_includes response.body, "made admin"
    assert @user.reload.has_role?("admin")
  end

  test "admin updates permitted user attributes and redirects" do
    patch "/admin/users/#{@user.id}", params: { user: { name: "Updated Name", title: "Updated Title", admin: true } }

    assert_redirected_to admin_users_path
    assert_equal "User #{@user.email} was successfully updated", flash[:notice]
    @user.reload
    assert_equal "Updated Name", @user.name
    assert_equal "Updated Title", @user.title
    assert_not @user.admin?
  end

  test "invalid update renders the index with an alert and does not persist" do
    original_name = @user.name

    patch "/admin/users/#{@user.id}", params: { user: { name: "" } }

    assert_response :unprocessable_content
    assert_equal "Failed to update user", flash[:alert]
    assert_select "h1", "User Management"
    assert_equal original_name, @user.reload.name
  end

  test "regular user cannot update or destroy another user" do
    sign_out @admin
    sign_in @user
    original_name = @admin.name

    patch "/admin/users/#{@admin.id}", params: { user: { name: "Changed" } }

    assert_redirected_to root_path
    assert_equal original_name, @admin.reload.name

    delete "/admin/users/#{@admin.id}"

    assert_redirected_to root_path
    assert User.exists?(@admin.id)
  end

  test "admin cannot delete the last admin" do
    delete "/admin/users/#{@admin.id}"

    assert_redirected_to admin_users_path
    assert_equal "Cannot delete the last admin user", flash[:alert]
    assert User.exists?(@admin.id)
  end

  test "admin deletes a regular user and persists the deletion" do
    @user.roles.clear
    user_id = @user.id

    delete "/admin/users/#{@user.id}"

    assert_redirected_to admin_users_path
    assert_equal "User #{@user.email} was successfully deleted", flash[:notice]
    assert_not User.exists?(user_id)
  end

  test "destroy returns a turbo stream that removes a regular user row" do
    @user.roles.clear
    user_id = @user.id

    delete "/admin/users/#{@user.id}", headers: { "Accept" => "text/vnd.turbo-stream.html" }

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, "user_row_#{user_id}"
    assert_includes response.body, "successfully deleted"
    assert_not User.exists?(user_id)
  end

  test "destroy returns a turbo stream alert instead of deleting the last admin" do
    delete "/admin/users/#{@admin.id}", headers: { "Accept" => "text/vnd.turbo-stream.html" }

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, "Cannot delete the last admin user"
    assert User.exists?(@admin.id)
  end
end
