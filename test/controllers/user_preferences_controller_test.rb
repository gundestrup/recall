require "test_helper"

class UserPreferencesControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:two)
  end

  test "signed-in user updates the daily new-card limit" do
    sign_in @user

    patch user_preference_path, params: { user_preference: { cards_per_session: 7 } }

    assert_redirected_to edit_user_registration_path
    assert_equal 7, @user.preference.reload.cards_per_session
    assert_equal "Learning settings were updated.", flash[:notice]
  end

  test "invalid daily new-card limit is rejected" do
    sign_in @user
    original = @user.preference.cards_per_session

    patch user_preference_path, params: { user_preference: { cards_per_session: 101 } }

    assert_redirected_to edit_user_registration_path
    assert_equal original, @user.preference.reload.cards_per_session
    assert flash[:alert].present?
  end

  test "signed-in user overrides the standard FSRS weights" do
    sign_in @user
    weights = FsrsScheduler::DEFAULT_WEIGHTS.dup
    weights[2] = 4.5

    patch user_preference_path, params: { user_preference: { fsrs_weights: weights.join(", ") } }

    assert_redirected_to edit_user_registration_path
    assert_equal weights, @user.preference.reload.fsrs_weights
  end

  test "invalid FSRS weights are rejected" do
    sign_in @user
    @user.preference.update!(fsrs_weights: FsrsScheduler::DEFAULT_WEIGHTS)

    patch user_preference_path, params: { user_preference: { fsrs_weights: "1, 2, 3" } }

    assert_redirected_to edit_user_registration_path
    assert_equal FsrsScheduler::DEFAULT_WEIGHTS, @user.preference.reload.fsrs_weights
    assert flash[:alert].present?
  end

  test "guest cannot update the daily new-card limit" do
    patch user_preference_path, params: { user_preference: { cards_per_session: 7 } }

    assert_redirected_to new_user_session_path
  end
end
