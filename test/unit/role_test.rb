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
class RoleTestSimple < ActiveSupport::TestCase
  def setup
    @role = Role.find_or_create_by!(name: "test_role_#{Time.current.to_i}") do |role|
      role.description = "Test role for testing"
    end
  end

  # Validations
  test "should be valid with valid attributes" do
    assert @role.valid?
  end

  test "should validate name presence" do
    role = Role.new(name: "", description: "Test role")
    assert_not role.valid?
    assert_includes role.errors[:name], "can't be blank"
  end

  test "should validate description presence" do
    role = Role.new(name: "test", description: "")
    assert_not role.valid?
    assert_includes role.errors[:description], "can't be blank"
  end

  test "should validate name uniqueness" do
    new_role = Role.new(name: @role.name, description: "Duplicate role")
    assert_not new_role.valid?
    assert_includes new_role.errors[:name], "has already been taken"
  end

  test "should allow different role names" do
    roles = %w[moderator editor viewer guest]

    roles.each do |role_name|
      # Skip if role already exists
      next if Role.exists?(name: role_name)

      role = Role.new(name: role_name, description: "#{role_name.capitalize} role")
      assert role.valid?, "Role '#{role_name}' should be valid"
    end
  end

  # Associations
  test "should have many user_roles" do
    assert_respond_to @role, :user_roles
    assert @role.user_roles.is_a?(ActiveRecord::Associations::CollectionProxy)
  end

  test "should have many users through user_roles" do
    assert_respond_to @role, :users
    assert @role.users.is_a?(ActiveRecord::Associations::CollectionProxy)
  end

  test "should add users through roles association" do
    user = users(:one)
    @role.users << user
    assert_includes @role.users, user
    assert_includes user.roles, @role
  end

  test "should remove users through roles association" do
    user = users(:one)
    @role.users << user
    @role.users.delete(user)

    assert_not_includes @role.users, user
    assert_not_includes user.roles, @role
  end

  # Instance Methods
  test "should respond to basic methods" do
    assert_respond_to @role, :name
    assert_respond_to @role, :description
    assert_respond_to @role, :created_at
    assert_respond_to @role, :updated_at
  end

  test "should return name as string representation" do
    assert_equal @role.name, @role.to_s
  end

  test "to_s should return the role name for a new role" do
    role = Role.new(name: "new_role", description: "A new role")
    assert_equal "new_role", role.to_s
  end

  # Class Methods
  test "should find roles by name" do
    # Create or find the admin role
    admin_role = Role.find_or_create_by!(name: "admin") do |role|
      role.description = "Administrator role"
    end
    assert_equal admin_role.name, admin_role.to_s
  end

  test "should create role with valid attributes" do
    new_role = Role.create!(name: "moderator", description: "Moderator role")
    assert new_role.persisted?
    assert_equal "moderator", new_role.name
    assert_equal "Moderator role", new_role.description
  end

  # Edge Cases
  test "should handle case sensitivity in name uniqueness" do
    test_role_name = "CaseTest_#{Time.current.to_i}"
    Role.create!(name: test_role_name, description: "Case test role")

    # Case-insensitive uniqueness is enforced via the unicode_lower expression index
    assert_raises(ActiveRecord::RecordInvalid) do
      Role.create!(name: test_role_name.downcase, description: "Case test role lowercase")
    end
  end

  test "should handle whitespace in names" do
    role_with_spaces = Role.create!(name: "super admin", description: "Super admin role")
    assert role_with_spaces.valid?
    assert_equal "super admin", role_with_spaces.name
  end

  test "should handle special characters in names" do
    special_roles = %w[admin-user moderator_2 editor@company guest#123]

    special_roles.each do |role_name|
      role = Role.new(name: role_name, description: "Special role: #{role_name}")
      assert role.valid?, "Role '#{role_name}' should be valid"
    end
  end

  test "should handle role without users" do
    empty_role = Role.create!(name: "empty", description: "Empty role")
    assert_empty empty_role.users
    assert_empty empty_role.user_roles
  end

  test "should handle role with multiple users" do
    user1 = users(:one)
    user2 = users(:two)

    @role.users << [ user1, user2 ]

    assert_equal 2, @role.users.count
    assert_includes @role.users, user1
    assert_includes @role.users, user2
  end

  # Integration Tests
  test "should work with user role assignment" do
    user = users(:one)
    @role.users << user
    assert user.has_role?(@role.name)
    assert user.has_role?("admin")
  end

  test "should work with user admin check" do
    user = users(:one)
    @role.users << user
    assert user.admin?
  end
end
