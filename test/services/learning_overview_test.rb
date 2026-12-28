# frozen_string_literal: true

require "test_helper"

class LearningOverviewTest < ActiveSupport::TestCase
  setup do
    @user = users(:three)
    @now = Time.current
  end

  test "a user who has rated nothing has an empty overview" do
    assert_predicate overview, :empty?
    assert_equal 0, overview.due_count
    assert_empty overview.weakest_piles
    assert_empty overview.difficult_cards
  end

  test "piles are ordered by how well they are remembered, with new cards counted apart" do
    learn(cards(:four), stability: 40, last_learned_at: @now - 1.day, next_review_at: @now + 39.days)
    learn(cards(:three), stability: 2, last_learned_at: @now - 30.days, next_review_at: @now - 28.days)

    weak, strong = overview.weakest_piles
    assert_equal [ piles(:three), 1, 1, 0 ], [ weak.pile, weak.due, weak.unseen, weak.mastered ]
    assert_equal [ piles(:four), 0, 1, 1 ], [ strong.pile, strong.due, strong.unseen, strong.mastered ]
    assert_operator weak.recall, :<, 0.8
    assert_operator strong.recall, :>, 0.95
  end

  test "a card forgotten today counts as forgotten, not as just seen" do
    learn(cards(:four), rating: 1, state: :relearning, last_learned_at: @now, next_review_at: @now + 10.minutes)

    assert_in_delta 0.0, overview.weakest_piles.first.recall
    assert_equal 1, overview.due_count
  end

  test "difficult cards are those forgotten most often and not mastered since" do
    learn(cards(:four), incorrect_count: 1)
    learn(cards(:five), incorrect_count: 4)
    learn(cards(:three), incorrect_count: 6, stability: 30)
    learn(cards(:seven), incorrect_count: 0)

    assert_equal [ cards(:five), cards(:four) ], overview.difficult_cards.map(&:card)
  end

  test "another user's progress and piles that are no longer public are left out" do
    learn(cards(:four), user: users(:two))
    learn(cards(:three))
    piles(:three).update_column(:published, false)

    assert_predicate overview, :empty?
  end

  private

  def overview = LearningOverview.new(@user, now: @now)

  def learn(card, user: @user, **attributes)
    UserLearning.create!({ user: user, card: card, state: :review, rating: 3, stability: 5, difficulty: 5, times_studied: 1,
                           last_learned_at: @now - 5.days, next_review_at: @now + 1.day }.merge(attributes))
  end
end
