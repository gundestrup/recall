# frozen_string_literal: true

require "test_helper"

# == Schema Information
#
# Table name: user_learnings
# Database name: primary
#
#  id              :integer          not null, primary key
#  correct_count   :integer          default(0), not null
#  difficulty      :float            default(0.0), not null
#  incorrect_count :integer          default(0), not null
#  lapses          :integer          default(0), not null
#  last_learned_at :datetime         not null
#  learning_step   :integer          default(0), not null
#  next_review_at  :datetime
#  rating          :integer          default(3), not null
#  scheduled_days  :integer          default(0), not null
#  stability       :float            default(0.0), not null
#  state           :integer          default("unseen"), not null
#  streak          :integer          default(0), not null
#  times_studied   :integer          default(0), not null
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  card_id         :integer          not null
#  user_id         :integer          not null
#
# Indexes
#
#  index_user_learnings_on_card_id                      (card_id)
#  index_user_learnings_on_user_id_and_card_id          (user_id,card_id) UNIQUE
#  index_user_learnings_on_user_id_and_last_learned_at  (user_id,last_learned_at)
#  index_user_learnings_on_user_id_and_next_review_at   (user_id,next_review_at)
#  index_user_learnings_on_user_id_and_rating           (user_id,rating)
#
# Foreign Keys
#
#  card_id  (card_id => cards.id)
#  user_id  (user_id => users.id)
#
class UserLearningTest < ActiveSupport::TestCase
  def setup
    @user = users(:one)
    @card = cards(:one)
    @user_learning = user_learnings(:one)
  end

  test "fixture is valid and belongs to its user and card" do
    assert @user_learning.valid?
    assert_equal @user, @user_learning.user
    assert_equal @card, @user_learning.card
    assert_includes @user.user_learnings, @user_learning
    assert_includes @card.user_learnings, @user_learning
    assert_includes @user.learned_cards, @card
    assert_includes @card.learners, @user
  end

  test "saving a second learning for the same user and card is rejected" do
    duplicate = @user_learning.dup

    assert_not duplicate.save
    assert_includes duplicate.errors[:user_id], "has already been taken"
    assert_equal 3, UserLearning.count
  end

  test "a user can persist learning for a different card" do
    learning = UserLearning.new(
      user: users(:two),
      card: cards(:two),
      last_learned_at: Time.current,
      rating: 3,
    )

    assert_difference "UserLearning.count", 1 do
      assert learning.save
    end
    assert_equal users(:two), learning.reload.user
    assert_equal cards(:two), learning.reload.card
  end

  test "rating accepts both boundary values and rejects values outside them" do
    [ 1, 4 ].each do |rating|
      @user_learning.rating = rating
      assert @user_learning.valid?, "expected rating #{rating} to be valid"
    end

    [ 0, 5 ].each do |rating|
      @user_learning.rating = rating
      assert_not @user_learning.valid?, "expected rating #{rating} to be invalid"
      assert_includes @user_learning.errors[:rating], "must be between 1 and 4"
    end
  end

  test "progress fields reject values below their lower boundaries" do
    invalid_values = {
      times_studied: -1,
      correct_count: -1,
      incorrect_count: -1,
      scheduled_days: -1,
    }

    invalid_values.each do |field, value|
      @user_learning.assign_attributes(field => value)
      assert_not @user_learning.valid?, "expected #{field} #{value} to be invalid"
      assert @user_learning.errors[field].any?
      @user_learning.assign_attributes(field => { times_studied: 0, correct_count: 0,
                                                  incorrect_count: 0, scheduled_days: 0 }.fetch(field))
    end
  end

  test "last learned time and associations are required" do
    @user_learning.last_learned_at = nil
    assert_not @user_learning.valid?
    assert_includes @user_learning.errors[:last_learned_at], "can't be blank"

    @user_learning.last_learned_at = Time.current
    @user_learning.user = nil
    assert_not @user_learning.valid?
    @user_learning.user = @user

    @user_learning.card = nil
    assert_not @user_learning.valid?
  end

  test "success rate is calculated from persisted progress counts" do
    @user_learning.update!(correct_count: 7, incorrect_count: 3)

    assert_equal 70.0, @user_learning.reload.success_rate

    @user_learning.update!(correct_count: 0, incorrect_count: 0)
    assert_equal 0.0, @user_learning.reload.success_rate
  end

  test "a remembered card updates the progress, schedules a later review and logs it" do
    learning = user_learnings(:three)

    assert_difference "CardReview.count", 1 do
      learning.review!(3)
    end
    learning.reload

    assert_equal [ 3, 2, 2, 3 ], [ learning.times_studied, learning.correct_count, learning.streak, learning.rating ]
    assert_operator learning.last_learned_at, :>, 1.second.ago
    assert_operator learning.stability, :>, 6.0
    assert_operator learning.scheduled_days, :>, 6
    assert_in_delta learning.last_learned_at + learning.scheduled_days.days, learning.next_review_at, 1.second

    review = CardReview.last
    assert_equal [ learning.user, learning.card, 3, "review" ], [ review.user, review.card, review.rating, review.state ]
    assert_equal [ 5, learning.scheduled_days ], [ review.elapsed_days, review.scheduled_days ]
  end

  test "a forgotten card goes to relearning, counts a lapse and resets the streak" do
    learning = user_learnings(:one)

    learning.review!(1)
    learning.reload

    assert_predicate learning, :state_relearning?
    assert_equal [ 6, 1, 0, 1 ], [ learning.times_studied, learning.incorrect_count, learning.streak, learning.lapses ]
    assert_operator learning.stability, :<, 30.0
    assert_in_delta learning.last_learned_at + 10.minutes, learning.next_review_at, 1.second
  end

  test "deleting a card or a user removes the review log" do
    user_learnings(:three).review!(3)
    cards(:one).destroy!
    assert_equal 0, CardReview.count

    UserLearning.record_review!(user: users(:three), card: cards(:three), rating: 3, times_studied: 0)
    users(:three).destroy!
    assert_equal 0, CardReview.count
  end

  test "scopes return records matching their Active Record predicates" do
    assert_equal [ user_learnings(:two) ], UserLearning.difficult.to_a
    assert_equal [ user_learnings(:one) ], UserLearning.easy.to_a
    assert_equal [ user_learnings(:two) ], UserLearning.due_for_review.to_a
    assert_equal [ user_learnings(:two), user_learnings(:one), user_learnings(:three) ],
                 UserLearning.recent.to_a
    assert_equal [ user_learnings(:one) ], UserLearning.mastered.to_a
  end
end
