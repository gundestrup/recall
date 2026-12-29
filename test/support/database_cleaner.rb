# Rails transactional tests provide database isolation for system tests.
class ActionDispatch::SystemTestCase
  teardown do
    Warden.test_reset!  # Also reset Warden
  end
end
