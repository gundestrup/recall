# frozen_string_literal: true

require "test_helper"

class FitFsrsParametersJobTest < ActiveJob::TestCase
  def setup
    @user = users(:one)
  end

  test "fits users with enough reviews and skips the rest" do
    pile = piles(:one)
    card = pile.cards.create!(head: "Card", front: "Q", back: "A", published: true)
    CardReview.insert_all!(
      FsrsParameterFitter::MIN_REVIEWS.times.map do |i|
        {
          user_id: @user.id, card_id: card.id, rating: UserLearning::RATINGS[:good],
          state: UserLearning.states[:review], elapsed_days: 1, scheduled_days: 1,
          reviewed_at: 1.year.ago + i.days
        }
      end
    )

    fitted_users = []
    original = FsrsParameterFitter.method(:fit!)
    FsrsParameterFitter.define_singleton_method(:fit!) { |user, **| fitted_users << user.id }
    begin
      FitFsrsParametersJob.new.perform
    ensure
      FsrsParameterFitter.define_singleton_method(:fit!, original)
    end

    assert_includes fitted_users, @user.id
    assert_not_includes fitted_users, users(:two).id
  end
end
