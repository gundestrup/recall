# frozen_string_literal: true

require "test_helper"

class StudyQueueTest < ActiveSupport::TestCase
  setup do
    @user = users(:two)
    @pile = piles(:four)
    @first = cards(:four)
    @second = cards(:five)
    @now = Time.current
  end

  test "new cards come in pile order" do
    @first.update_column(:position, 9)

    assert_equal @second, queue.next_card
    assert_equal 2, queue.unseen_count
    assert_equal 0, queue.due_count
    assert_nil queue.next_review_at
  end

  test "due cards come before new cards, the longest overdue first" do
    learn(@second, state: :review, next_review_at: @now - 1.day)
    assert_equal @second, queue.next_card

    learn(@first, state: :review, next_review_at: @now - 2.days)
    assert_equal @first, queue.next_card
    assert_equal 2, queue.due_count
  end

  test "a card in a learning step waits behind new cards but is shown early when nothing else is left" do
    learn(@first, state: :learning, next_review_at: @now + 10.minutes)
    assert_equal @second, queue.next_card

    learn(@second, state: :review, next_review_at: @now + 5.minutes)
    assert_equal @first, queue.next_card
    assert_equal 1, queue.due_count
  end

  test "nothing is left when every card is due later" do
    learn(@first, state: :review, next_review_at: @now + 3.days)
    learn(@second, state: :relearning, next_review_at: @now + 1.hour)

    assert_nil queue.next_card
    assert_not queue.empty?
    assert_in_delta @now + 1.hour, Time.zone.parse(queue.next_review_at.to_s), 1
  end

  test "another user's progress and unpublished cards do not count" do
    learn(@first, user: users(:three), state: :review, next_review_at: @now - 1.day)
    @second.update_column(:published, false)

    assert_equal @first, queue.next_card
    assert_equal 1, queue.unseen_count
    assert_equal 0, queue.due_count
    assert_predicate StudyQueue.new(@user, piles(:one).cards.published), :empty?
  end

  test "new cards stop at the daily limit, reviews do not, and tomorrow brings more" do
    @user.preference.update!(cards_per_session: 1)
    UserLearning.record_review!(user: @user, card: @first, rating: 4, times_studied: 0)

    assert_nil queue.next_card
    assert_equal [ 0, 1 ], [ queue.unseen_count, queue.held_back_count ]
    assert_equal @second, StudyQueue.new(@user, @pile.cards.published, limit_new: false, now: @now).next_card
    assert_equal @second, StudyQueue.new(@user, @pile.cards.published, now: @now + 1.day).next_card

    UserLearning.last.update!(next_review_at: @now - 1.minute)
    assert_equal @first, queue.next_card
  end

  test "users without saved preferences get the default limit" do
    assert_nil users(:three).user_preference
    assert_equal 2, StudyQueue.new(users(:three), @pile.cards.published).unseen_count
  end

  private

  def queue = StudyQueue.new(@user, @pile.cards.published, now: @now)

  def learn(card, state:, next_review_at:, user: @user)
    UserLearning.create!(user: user, card: card, state: state, next_review_at: next_review_at, last_learned_at: @now - 5.days)
  end
end
