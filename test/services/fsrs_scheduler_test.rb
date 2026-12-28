# frozen_string_literal: true

require "test_helper"

class FsrsSchedulerTest < ActiveSupport::TestCase
  # Memory state, card state and learning steps must match the official TypeScript implementation. The gem
  # may differ from it by a day when the four ratings would give almost the same short interval, and it keeps to
  # the maximum interval of 100 years where the reference goes a day or two over.
  test "matches the reference results of ts-fsrs" do
    sequences = JSON.parse(file_fixture("fsrs_reference.json").read).fetch("sequences")
    assert_equal 40, sequences.size

    sequences.each_with_index do |sequence, index|
      learning = new_learning
      sequence.each_with_index do |expected, step|
        message = "sequence #{index}, review #{step}"
        rate(learning, expected["rating"], Time.zone.parse(expected["at"]))

        assert_equal expected["state"], UserLearning.states[learning.state], message
        assert_in_delta expected["stability"], learning.stability, expected["stability"] * 1e-5, message
        assert_in_delta expected["difficulty"], learning.difficulty, 1e-5, message
        assert_in_delta [ expected["scheduled_days"], FsrsRuby::Constants::DEFAULT_MAXIMUM_INTERVAL ].min, learning.scheduled_days, 1, message
        assert_equal Time.zone.parse(expected["due"]), learning.next_review_at, message if learning.scheduled_days.zero?
      end
    end
  end

  test "intervals grow in days, also with times in the application's time zone" do
    Time.use_zone("Copenhagen") do
      learning = new_learning
      now = Time.zone.local(2026, 1, 1, 12)
      days = 6.times.map do
        rate(learning, 3, now)
        now = learning.next_review_at
        learning.scheduled_days
      end

      assert_equal [ 0, 2, 11, 46, 163, 498 ], days
    end
  end

  test "due times are offered for every rating and never shrink with a better one" do
    now = Time.current
    due = FsrsScheduler.new.due_times(new_learning, at: now)

    assert_equal UserLearning::RATINGS.values, due.keys
    assert_equal due.values.sort, due.values
    assert_equal now + 1.minute, due[1]
    assert_equal now + 10.minutes, due[3]
  end

  test "custom weights change the schedule" do
    now = Time.current
    weights = FsrsScheduler::DEFAULT_WEIGHTS.dup
    weights[2] = 5.0

    default = FsrsScheduler.new.review(new_learning, 3, at: now)
    custom = FsrsScheduler.new(weights: weights).review(new_learning, 3, at: now)

    assert_in_delta 2.3065, default[:attributes][:stability], 0.001
    assert_in_delta 5.0, custom[:attributes][:stability], 0.001
  end

  test "uses the user's preference weights when set, otherwise the standard weights" do
    weights = FsrsScheduler::DEFAULT_WEIGHTS.dup
    weights[2] = 5.0
    user = users(:one)
    user.create_user_preference!(fsrs_weights: weights)
    now = Time.current

    custom = FsrsScheduler.for(user).review(new_learning, 3, at: now)
    standard = FsrsScheduler.for(users(:three)).review(new_learning, 3, at: now)

    assert_in_delta 5.0, custom[:attributes][:stability], 0.001
    assert_in_delta 2.3065, standard[:attributes][:stability], 0.001
  end

  private

  def new_learning
    UserLearning.new(user: users(:one), card: cards(:three))
  end

  def rate(learning, rating, at)
    result = FsrsScheduler.new.review(learning, rating, at: at)
    learning.assign_attributes(result[:attributes].merge(last_learned_at: at, times_studied: learning.times_studied + 1))
  end
end
