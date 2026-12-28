require "test_helper"

# The status helpers of UserLearning. Scheduling is tested in FsrsSchedulerTest.
class UserLearningReviewTest < ActiveSupport::TestCase
  setup do
    @learning = UserLearning.new(user: users(:one), card: cards(:one), last_learned_at: Time.current)
  end

  test "mastered needs a card in review that is remembered for three weeks" do
    @learning.assign_attributes(state: :review, stability: 21)
    assert @learning.mastered?

    @learning.stability = 20.9
    assert_not @learning.mastered?, "a short memory is not mastery"

    @learning.assign_attributes(state: :relearning, stability: 40)
    assert_not @learning.mastered?, "a card that was just forgotten is not mastery"
  end

  test "review uses the user's FSRS weights" do
    weights = FsrsScheduler::DEFAULT_WEIGHTS.dup
    weights[2] = 5.0
    user = users(:one)
    user.create_user_preference!(fsrs_weights: weights)
    learning = UserLearning.new(user: user, card: cards(:three))

    learning.review!(UserLearning::RATINGS[:good], at: Time.current)

    assert_in_delta 5.0, learning.stability, 0.001
  end
end
