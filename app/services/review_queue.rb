# frozen_string_literal: true

# The cards that are due across all piles a user may learn. It never brings new cards: they are started from a
# pile or a category, where the daily limit applies.
class ReviewQueue < StudyQueue
  def self.learnable_cards(user, category: nil)
    piles = Pile.accessible_by(Ability.new(user), :learn).where.not(category_id: nil)
    piles = piles.where(category: category) if category
    Card.published.where(pile_id: piles.select(:id))
  end

  def initialize(user, now: Time.current)
    super(user, self.class.learnable_cards(user), now: now)
  end

  def unseen_count = 0

  def held_back_count = 0
end
