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
class UserRoleTest < ActiveSupport::TestCase
  setup do
    @user = users(:three)
    @role = roles(:admin)
  end

  test "persists a role assignment with its user and role" do
    assignment = UserRole.create!(user: @user, role: @role)

    reloaded = UserRole.find(assignment.id)

    assert_predicate reloaded, :persisted?
    assert_equal @user, reloaded.user
    assert_equal @role, reloaded.role
    assert_equal @user.id, reloaded.user_id
    assert_equal @role.id, reloaded.role_id
  end

  test "belongs to the assigned user and role through persisted associations" do
    assignment = UserRole.create!(user: @user, role: @role)

    assert_equal [ assignment ], @user.reload.user_roles.where(id: assignment.id).to_a
    assert_equal [ assignment ], @role.reload.user_roles.where(id: assignment.id).to_a
    assert_includes @user.roles, @role
    assert_includes @role.users, @user
  end

  test "rejects a duplicate user and role assignment" do
    UserRole.create!(user: @user, role: @role)
    duplicate = UserRole.new(user: @user, role: @role)

    assert_not duplicate.valid?
    assert_includes duplicate.errors[:user_id], "has already been taken"
    assert_raises(ActiveRecord::RecordInvalid) { duplicate.save! }
  end

  test "requires both a user and a role" do
    without_user = UserRole.new(role: @role)
    without_role = UserRole.new(user: @user)

    assert_not without_user.valid?
    assert_includes without_user.errors[:user], "must exist"
    assert_not without_role.valid?
    assert_includes without_role.errors[:role], "must exist"
    assert_not UserRole.exists?(user: nil, role: @role)
    assert_not UserRole.exists?(user: @user, role: nil)
  end

  test "destroying an assignment removes it from both collections" do
    assignment = UserRole.create!(user: @user, role: @role)
    assignment_id = assignment.id

    assert_difference "UserRole.count", -1 do
      assignment.destroy!
    end

    assert_raises(ActiveRecord::RecordNotFound) { UserRole.find(assignment_id) }
    assert_not_includes @user.reload.roles, @role
    assert_not_includes @role.reload.users, @user
  end
end
