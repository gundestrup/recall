# Service for handling search functionality across multiple models
class SearchService
  # Rows shown of each kind. The total still counts every match.
  RESULT_LIMIT = 50

  attr_reader :query, :sort, :user

  def initialize(query: nil, sort: "created_at_desc", user: nil)
    @query = query.to_s.strip
    @sort = sort
    @user = user
    @ability = Ability.new(user)
  end

  def results
    categories = search_categories
    piles = search_piles
    cards = search_cards
    counts = [ categories, piles, cards ].map { |relation| count_for(relation) }
    total_count = counts.sum

    {
      categories: categories.limit(RESULT_LIMIT),
      piles: piles.limit(RESULT_LIMIT),
      cards: cards.limit(RESULT_LIMIT),
      total_count: total_count,
      limited: counts.any? { |count| count > RESULT_LIMIT },
      empty_state: total_count.zero?,
    }
  end

  private

  def search_categories
    return Category.none if @query.blank?

    results = Category.accessible_by(@ability).search_by_name(@query).unscope(:select)
    return results if sort == "relevance"

    results.reorder(sort_order)
  end

  def search_piles
    return Pile.none if @query.blank?

    results = Pile.accessible_by(@ability).search_by_content(@query).preload(:category).unscope(:select)
    return results if sort == "relevance"

    results.reorder(sort_order)
  end

  def search_cards
    return Card.none if @query.blank?

    results = Card.accessible_by(@ability).search_by_rich_text(@query, %i[head front back]).preload(pile: :category)
    order = case sort
    when "name" then { head: :asc }
    when "name_reverse" then { head: :desc }
    else { created_at: :desc }
    end
    results.reorder(order)
  end

  def count_for(relation)
    relation.unscope(:select, :order).count
  end

  def sort_order(name_column = :name)
    case sort
    when "name" then { name_column => :asc }
    when "name_reverse" then { name_column => :desc }
    else { created_at: :desc }
    end
  end
end
