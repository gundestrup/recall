# frozen_string_literal: true

# What a user knows and where the gaps are, for the private part of the profile page. Only cards the user has
# rated count as known or forgotten; the others are reported as new.
class LearningOverview
  LIMIT = 10

  PileProgress = Data.define(:pile, :recall, :due, :unseen, :mastered)

  def initialize(user, now: Time.current)
    @user = user
    @now = now
    @cards = ReviewQueue.learnable_cards(user)
  end

  def empty? = learnings.empty?

  def due_count = learnings.count { |learning| due?(learning) }

  # Started piles, the least remembered first.
  def weakest_piles
    piles = learnings.group_by { |learning| learning.card.pile }.map { |pile, started| progress(pile, started) }
    piles.sort_by { |progress| [ progress.recall, progress.pile.name ] }.first(LIMIT)
  end

  # Cards forgotten most often, without those that have been mastered since.
  def difficult_cards
    learnings.select { |learning| learning.incorrect_count.positive? && !learning.mastered? }
             .sort_by { |learning| [ -learning.incorrect_count, learning.stability, learning.id ] }
             .first(LIMIT)
  end

  private

  def learnings
    @learnings ||= UserLearning.where(user: @user, card_id: @cards.select(:id)).where.not(state: :unseen)
                               .includes(card: { pile: :category }).to_a
  end

  def progress(pile, started)
    PileProgress.new(
      pile: pile,
      recall: started.sum { |learning| recall(learning) } / started.size,
      due: started.count { |learning| due?(learning) },
      unseen: card_counts.fetch(pile.id) - started.size,
      mastered: started.count(&:mastered?)
    )
  end

  # FSRS counts whole days, so a card that was forgotten today would look perfectly remembered. It counts as
  # forgotten until it has been answered correctly.
  def recall(learning)
    return 0.0 if learning.rating == UserLearning::RATINGS[:again]

    scheduler.recall_probability(learning, at: @now)
  end

  # The same cards as StudyQueue#due_count.
  def due?(learning)
    ahead = learning.state_review? ? 0 : StudyQueue::LEARN_AHEAD
    learning.next_review_at <= @now + ahead
  end

  def card_counts
    @card_counts ||= @cards.group(:pile_id).count
  end

  def scheduler
    @scheduler ||= FsrsScheduler.for(@user)
  end
end
