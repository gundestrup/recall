require "test_helper"

module ApplicationCable
  class ConnectionTest < ActiveSupport::TestCase
    User = Struct.new(:id)

    test "connect assigns the verified user" do
      user = User.new(1)
      connection = build_connection(user)

      connection.connect

      assert_equal user, connection.current_user
    end

    test "connect rejects an unauthorized connection when no user is verified" do
      rejected = false
      connection = build_connection(nil)
      connection.define_singleton_method(:reject_unauthorized_connection) do
        rejected = true
      end

      connection.connect

      assert rejected
      assert_equal true, connection.current_user
    end

    test "find_verified_user returns the warden user" do
      user = User.new(2)
      connection = build_connection(user)

      assert_equal user, connection.send(:find_verified_user)
    end

    test "find_verified_user rejects when warden has no user" do
      rejected = false
      connection = build_connection(nil)
      connection.define_singleton_method(:reject_unauthorized_connection) do
        rejected = true
      end

      assert_equal true, connection.send(:find_verified_user)
      assert rejected
    end

    test "connect rejects when find_verified_user returns falsy" do
      call_count = 0
      connection = build_connection(nil)
      connection.define_singleton_method(:reject_unauthorized_connection) do
        call_count += 1
        nil
      end

      connection.connect

      # reject_unauthorized_connection called twice: once in find_verified_user,
      # once in connect's `unless current_user` guard
      assert_equal 2, call_count
    end

    private

    def build_connection(user)
      connection = ApplicationCable::Connection.allocate
      warden = Struct.new(:user).new(user)
      connection.define_singleton_method(:env) { { "warden" => warden } }
      connection.define_singleton_method(:reject_unauthorized_connection) { }
      connection
    end
  end
end
