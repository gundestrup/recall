# frozen_string_literal: true

require "test_helper"

# == Schema Information
#
# Table name: user_preferences
# Database name: primary
#
#  id                :integer          not null, primary key
#  cards_per_session :integer          default(20), not null
#  fsrs_weights      :json
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  user_id           :integer          not null
#
# Indexes
#
#  index_user_preferences_on_user_id  (user_id) UNIQUE
#
# Foreign Keys
#
#  user_id  (user_id => users.id)
#
class UserPreferenceTest < ActiveSupport::TestCase
  test "belongs to a user and is returned by the user's association" do
    preference = user_preferences(:two)
    user = users(:two)

    assert_equal user, preference.user
    assert_equal preference, user.user_preference
  end

  test "is valid with the fixture's persisted preference values" do
    preference = user_preferences(:two)

    assert_predicate preference, :persisted?
    assert_predicate preference, :valid?
    assert_equal 30, preference.cards_per_session
  end

  test "requires a user" do
    preference = UserPreference.new(user: nil)

    assert_not_predicate preference, :valid?
    assert_includes preference.errors[:user], "must exist"
  end

  test "allows only one persisted preference per user" do
    user = users(:two)
    duplicate = UserPreference.new(user: user)

    assert_not_predicate duplicate, :valid?
    assert_includes duplicate.errors[:user], "has already been taken"
  end

  test "enforces one preference per user at the database level" do
    index = ActiveRecord::Base.connection.indexes(:user_preferences).find do |candidate|
      candidate.name == "index_user_preferences_on_user_id"
    end

    assert_predicate index, :present?
    assert index.unique

    user = users(:two)
    assert_raises(ActiveRecord::RecordNotUnique) do
      UserPreference.insert!({
        user_id: user.id,
        cards_per_session: 20,
        created_at: Time.current,
        updated_at: Time.current,
      })
    end
  end

  test "validates the cards-per-session boundaries" do
    preference = UserPreference.new(user: users(:one))

    preference.cards_per_session = 0
    assert_not_predicate preference, :valid?

    preference.cards_per_session = 101
    assert_not_predicate preference, :valid?

    preference.cards_per_session = 100
    assert_predicate preference, :valid?
    assert_empty preference.errors[:cards_per_session]
  end

  test "applies defaults to nil values when a new record is initialized" do
    preference = UserPreference.new(
      user: users(:one),
      cards_per_session: nil
    )

    assert_equal 20, preference.cards_per_session
  end

  test "persists defaults and explicit preference fields" do
    preference = UserPreference.create!(user: users(:one))
    reloaded = UserPreference.find(preference.id)

    assert_equal users(:one), reloaded.user
    assert_equal 20, reloaded.cards_per_session

    reloaded.update!(cards_per_session: 50)
    reloaded.reload

    assert_equal 50, reloaded.cards_per_session
  end

  test "parses and stores custom FSRS weights from a comma-separated string" do
    weights = FsrsScheduler::DEFAULT_WEIGHTS.dup
    weights[2] = 4.5
    preference = UserPreference.new(user: users(:one), fsrs_weights: weights.join(", "))

    assert_predicate preference, :valid?
    assert_equal weights, preference.fsrs_weights

    preference.save!
    assert_equal weights, preference.reload.fsrs_weights
  end

  test "blank FSRS weights mean the standard defaults" do
    preference = user_preferences(:two)

    preference.fsrs_weights = " "
    assert_predicate preference, :valid?
    assert_nil preference.fsrs_weights
  end

  test "rejects FSRS weights that are not 21 finite numbers" do
    preference = UserPreference.new(user: users(:one))

    preference.fsrs_weights = "1, 2, 3"
    assert_not_predicate preference, :valid?
    assert_includes preference.errors[:fsrs_weights], "FSRS parameters must be 21 finite numbers"

    preference.fsrs_weights = (FsrsScheduler::DEFAULT_WEIGHTS + [ 1 ]).join(", ")
    assert_not_predicate preference, :valid?

    preference.fsrs_weights = FsrsScheduler::DEFAULT_WEIGHTS.dup.tap { |w| w[0] = "nope" }
    assert_not_predicate preference, :valid?
  end

  test "user preference helper creates and persists a preference when absent" do
    user = users(:one)

    assert_nil user.user_preference

    preference = user.preference

    assert_predicate preference, :persisted?
    assert_equal user, preference.user
    assert_equal preference, user.reload.user_preference
    assert_equal 20, preference.cards_per_session
  end
end
