# frozen_string_literal: true

require "test_helper"

class FsrsParameterFitterTest < ActiveSupport::TestCase
  def setup
    @user = users(:one)
    @pile = piles(:one)
  end

  test "returns nil and stores nothing below the review minimum" do
    add_reviews(@user, cards: 2, reviews_each: 3)

    assert_nil FsrsParameterFitter.new(@user, min_reviews: 500, max_evaluations: 30).fit!
    assert_nil @user.preference.fsrs_weights
  end

  test "stores fitted weights when they predict the history better than the defaults" do
    # A user who remembers everything even after long gaps: the defaults predict
    # a much lower recall, so a fit has plenty of room to improve.
    add_reviews(@user, cards: 8, reviews_each: 8, gap_days: 30, rating: UserLearning::RATINGS[:easy])

    result = FsrsParameterFitter.new(@user, min_reviews: 50, max_evaluations: 400).fit!

    assert_not_nil result
    assert_equal 21, result.weights.size
    assert result.weights.all? { |w| w.is_a?(Numeric) && w.finite? }
    assert_operator result.loss, :<, result.default_loss
    assert_equal result.weights, @user.preference.reload.fsrs_weights
  end

  test "keeps the defaults when the fit cannot beat them" do
    # Single reviews only seed the memory state, nothing is scored: every
    # candidate scores 0, so the fit can never improve on the defaults.
    add_reviews(@user, cards: 60, reviews_each: 1)

    fitter = FsrsParameterFitter.new(@user, min_reviews: 10, max_evaluations: 50)
    result = fitter.fit!

    assert_nil result
    assert_nil @user.preference.reload.fsrs_weights
  end

  private

  # Writes card_reviews rows directly: the learning flow is tested elsewhere,
  # this test only needs history to replay.
  def add_reviews(user, cards:, reviews_each:, gap_days: 5, rating: UserLearning::RATINGS[:good])
    base = 1.year.ago
    cards.times do |card_index|
      card = @pile.cards.create!(head: "Card #{card_index}", front: "Q", back: "A", published: true)
      rows = reviews_each.times.map do |review_index|
        {
          user_id: user.id,
          card_id: card.id,
          rating: rating,
          state: UserLearning.states[review_index.zero? ? :learning : :review],
          elapsed_days: review_index.zero? ? 0 : gap_days,
          scheduled_days: gap_days,
          reviewed_at: base + (review_index * gap_days).days,
        }
      end
      CardReview.insert_all!(rows)
    end
  end
end
