# frozen_string_literal: true

# A learning session with all piles of a category: due cards first, then new cards at random. The daily limit of
# new cards applies to the category as a whole.
class CategoryQueue < StudyQueue
  def initialize(user, category, limit_new: true, now: Time.current)
    super(user, ReviewQueue.learnable_cards(user, category: category), limit_new: limit_new, now: now)
  end

  private

  def next_unseen = unseen.order(Arel.sql("RANDOM()")).first
end
