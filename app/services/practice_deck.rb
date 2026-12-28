# frozen_string_literal: true

# Every published card of a category in random order, for practice that saves nothing. The seed fixes the order,
# so a visitor can page through all cards without repeats and without anything being stored.
class PracticeDeck
  attr_reader :seed, :page

  def initialize(user, category, seed: nil, page: 1)
    @cards = ReviewQueue.learnable_cards(user, category: category)
    @seed = seed.present? ? seed.to_i % (2**32) : Random.new_seed % (2**32)
    @page = page.to_i.clamp(1, [ size, 1 ].max)
  end

  def size = ids.size

  def card
    @card ||= @cards.find_by(id: ids[page - 1])
  end

  def previous_page = (page - 1 if page > 1)

  def next_page = (page + 1 if page < size)

  private

  def ids
    @ids ||= @cards.order(:id).ids.shuffle(random: Random.new(@seed))
  end
end
