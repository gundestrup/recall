require "test_helper"

# == Schema Information
#
# Table name: roles
# Database name: primary
#
#  id          :integer          not null, primary key
#  description :text
#  hierarchy   :integer          default(0)
#  name        :string           not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#
# Indexes
#
#  index_roles_on_name  (name) UNIQUE
#
class RoleTest < ActiveSupport::TestCase
  test "persists a role and reloads its attributes" do
    role = Role.create!(name: "reviewer", description: "Can review content", hierarchy: 3)

    reloaded = Role.find(role.id)

    assert_predicate reloaded, :persisted?
    assert_equal "reviewer", reloaded.name
    assert_equal "Can review content", reloaded.description
    assert_equal 3, reloaded.hierarchy
    assert_equal "reviewer", reloaded.to_s
  end

  test "requires a name and description" do
    role = Role.new(name: nil, description: nil)

    assert_not role.valid?
    assert_includes role.errors[:name], "can't be blank"
    assert_includes role.errors[:description], "can't be blank"
    assert_not role.save
  end

  test "rejects a role name that differs only by case" do
    duplicate = Role.new(name: roles(:admin).name.upcase, description: "Another description")

    assert_not duplicate.valid?
    assert_includes duplicate.errors[:name], "has already been taken"
    assert_not duplicate.save
  end

  test "assigning a user through users persists a user role" do
    role = roles(:user)
    user = users(:one)

    assert_difference "UserRole.count", 1 do
      role.users << user
    end

    assignment = UserRole.find_by!(role: role, user: user)
    assert_equal role, assignment.role
    assert_equal user, assignment.user
    assert_includes role.reload.users, user
    assert_includes user.reload.roles, role
    assert user.has_role?(role.name)
  end

  test "deleting a user through users removes the persisted assignment" do
    role = roles(:user)
    user = users(:one)
    role.users << user

    assert_difference "UserRole.count", -1 do
      role.users.delete(user)
    end

    assert_not UserRole.exists?(role: role, user: user)
    assert_not_includes role.reload.users, user
    assert_not_includes user.reload.roles, role
  end

  test "an admin role assignment is reflected by the user role helpers" do
    user = users(:three)
    role = roles(:admin)

    UserRole.create!(user: user, role: role)

    assert user.reload.has_role?("admin")
    assert user.admin?
  end
end
