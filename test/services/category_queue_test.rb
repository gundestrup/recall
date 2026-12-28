# frozen_string_literal: true

require "test_helper"

class CategoryQueueTest < ActiveSupport::TestCase
  setup do
    @user = users(:three)
    @category = categories(:one)
    @cards = [ cards(:four), cards(:five) ]
    @cards << piles(:four).cards.create!(head: "Third", front: "Q", back: "A", published: true)
    pile = @category.piles.create!(name: "Second pile", user: users(:two), published: true)
    @cards << pile.cards.create!(head: "Fourth", front: "Q", back: "A", published: true)
  end

  test "new cards come at random from every public pile of the category, and only from those" do
    seen = UserLearning.uncached { 100.times.map { queue.next_card } }.uniq

    assert_equal @cards.map(&:id).sort, seen.map(&:id).sort
    assert_equal 4, queue.unseen_count
  end

  test "due cards come before new cards" do
    UserLearning.create!(user: @user, card: cards(:five), state: :review, last_learned_at: 5.days.ago, next_review_at: 1.day.ago)

    assert_equal cards(:five), queue.next_card
    assert_equal 1, queue.due_count
  end

  test "the daily limit counts new cards of the whole category, also when they were learned in a pile" do
    @user.preference.update!(cards_per_session: 2)
    @cards.first(2).each { |card| UserLearning.record_review!(user: @user, card: card, rating: 4, times_studied: 0) }

    assert_nil queue.next_card
    assert_equal 2, queue.held_back_count
    assert_not_nil CategoryQueue.new(@user, @category, limit_new: false).next_card
  end

  private

  def queue = CategoryQueue.new(@user, @category)
end
