# Statistics concern for centralized statistics management
# Provides reusable statistics methods for models and controllers
module StatisticsConcern
  extend ActiveSupport::Concern

  # How long the public statistics are reused. Popularity counters change without touching
  # updated_at, so a short expiry is simpler and safer than a version key.
  STATISTICS_TTL = 5.minutes

  class_methods do
    # Drops the cached statistics (after an import, or from the console).
    def expire_statistics_cache
      %w[frontpage detailed].each { |name| Rails.cache.delete("statistics/#{name}") }
    end

    # Counts everything, drafts included. For admins; the public pages use detailed_statistics.
    def basic_statistics
      {
        total_categories: Category.count,
        total_piles: Pile.count,
        total_cards: Card.count,
        total_users: User.count,
      }
    end

    # Detailed statistics for statistics page
    def detailed_statistics
      cached_statistics("detailed") { uncached_detailed_statistics }
    end

    # Frontpage statistics for home page
    def frontpage_statistics
      cached_statistics("frontpage") do
        {
          popular_piles: visible_piles.popular(5),
          recent_piles: visible_piles.recent(5),
        }
      end
    end

    # Used by detailed_statistics; not part of the public interface.
    def uncached_detailed_statistics
      {
        total_categories: publicly_visible(Category).count,
        total_piles: publicly_visible(Pile).count,
        total_cards: publicly_visible(Card).count,
        total_users: User.confirmed.count,
        popular_piles: visible_piles.popular(5),
        recent_piles: visible_piles.recent(5),
        recent_cards: visible_cards.recent(5),
        updated_cards: visible_cards.recently_updated(5),
        top_card_creators: top_card_creators(5),
        top_pile_creators: top_pile_creators(5),
      }
    end

    private

    # The statistics are shown to everyone and cached for everyone, so they hold only what a guest may read.
    def publicly_visible(model)
      model.accessible_by(Ability.new(nil))
    end

    # The pages link to every record through its parents. Loaded here, the parents are cached with the record.
    def visible_piles = publicly_visible(Pile).preload(:category)
    def visible_cards = publicly_visible(Card).preload(pile: :category)

    # Low-level caching: the block's result is stored for STATISTICS_TTL. Relations are loaded
    # first so the cache holds plain records, not a query that would run again on every read.
    def cached_statistics(name, &block)
      load_all = ->(hash) { hash.transform_values { |value| value.respond_to?(:load) ? value.load.to_a : value } }
      return load_all.call(yield) unless ActionController::Base.perform_caching

      Rails.cache.fetch("statistics/#{name}", expires_in: STATISTICS_TTL, race_condition_ttl: 10.seconds) do
        load_all.call(yield)
      end
    end

    # Top creators by number of cards created
    def top_card_creators(limit = 5)
      User.top_card_creators(limit)
    end

    # Top creators by popularity of their piles
    def top_pile_creators(limit = 5)
      User.top_pile_creators(limit)
    end
  end
end
