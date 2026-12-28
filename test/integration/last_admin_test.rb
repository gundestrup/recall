# frozen_string_literal: true

require "test_helper"

# Someone must always be left who can open the admin area.
class LastAdminTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @admin = users(:one)
    @other = users(:two)
    sign_in @admin
  end

  test "the last admin cannot be demoted" do
    patch toggle_admin_admin_user_path(@admin)

    assert_equal "Cannot remove the last admin", flash[:alert]
    assert @admin.reload.has_role?(:admin)
    assert @admin.admin?
  end

  test "the last admin cannot be demoted through a turbo stream" do
    patch toggle_admin_admin_user_path(@admin), as: :turbo_stream

    assert_includes response.body, "Cannot remove the last admin"
    assert @admin.reload.has_role?(:admin)
  end

  test "the last admin cannot cancel their account" do
    assert_no_difference("User.count") { delete user_registration_path, params: { current_password: "password1234" } }

    assert_redirected_to edit_user_registration_path
    assert_equal "You are the only admin. Make someone else an admin before you cancel your account.", flash[:alert]
  end

  test "a user with only the admin flag does not count as another admin" do
    @other.update!(admin: true)

    patch toggle_admin_admin_user_path(@admin)

    assert @admin.reload.has_role?(:admin)
  end

  test "an admin can be demoted or leave when another admin remains" do
    patch toggle_admin_admin_user_path(@other)
    assert @other.reload.has_role?(:admin)
    patch toggle_admin_admin_user_path(@other)
    assert_not @other.reload.admin?

    patch toggle_admin_admin_user_path(@other)
    assert_difference("User.count", -1) { delete user_registration_path, params: { current_password: "password1234" } }
  end

  test "an ordinary user can still cancel their account" do
    sign_in @other

    assert_difference("User.count", -1) { delete user_registration_path, params: { current_password: "password1234" } }
  end
end
