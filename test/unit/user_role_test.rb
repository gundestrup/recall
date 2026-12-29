require "test_helper"

# == Schema Information
#
# Table name: user_roles
# Database name: primary
#
#  id         :integer          not null, primary key
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  role_id    :integer          not null
#  user_id    :integer          not null
#
# Indexes
#
#  index_user_roles_on_role_id              (role_id)
#  index_user_roles_on_user_id              (user_id)
#  index_user_roles_on_user_id_and_role_id  (user_id,role_id) UNIQUE
#
# Foreign Keys
#
#  role_id  (role_id => roles.id)
#  user_id  (user_id => users.id)
#
class UserRoleTestMinimal < ActiveSupport::TestCase
  def setup
    @user = users(:one)
    @role = Role.find_or_create_by!(name: "admin_test_#{Time.current.to_i}") do |role|
      role.description = "Administrator role for testing"
    end
    @user_role = UserRole.create!(user: @user, role: @role)
  end

  test "should be valid with valid attributes" do
    assert @user_role.valid?
  end

  test "should belong to user" do
    assert_respond_to @user_role, :user
    assert_equal @user, @user_role.user
  end

  test "should belong to role" do
    assert_respond_to @user_role, :role
    assert_equal @role, @user_role.role
  end

  test "should reject duplicate user and role assignments" do
    duplicate = UserRole.new(user: @user, role: @role)

    assert_not duplicate.valid?
    assert_includes duplicate.errors[:user_id], "has already been taken"
  end

  test "should require a user" do
    user_role = UserRole.new(role: @role)

    assert_not user_role.valid?
    assert user_role.errors[:user].any?
  end

  test "should require a role" do
    user_role = UserRole.new(user: @user)

    assert_not user_role.valid?
    assert user_role.errors[:role].any?
  end
end
