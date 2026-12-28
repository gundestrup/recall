# Controller for RSS/JSON feeds
# Handles all feed functionality in one place following Rails 8 best practices
class FeedsController < ApplicationController
  skip_before_action :verify_authenticity_token, only: [ :index, :global, :category ]
  cache_publicly ttl: 5.minutes
  # Feeds are open to all users - authorization handled by filtering published content only

  # GET /feeds (all recent piles from published categories)
  # GET /feeds.json (JSON format)
  # GET /feeds.xml (XML format)
  # GET /feeds.rss (RSS format)
  def index
    @categories = Category.accessible_by(guest_ability).alphabetical
    @piles = recent_piles_from_published_categories
    respond_to do |format|
      format.html { render :index }  # For debugging
      format.json { render json: feed_json(@piles, t("feeds.feed.latest_piles")) }
      format.xml  { render xml: feed_xml(@piles, t("feeds.feed.latest_piles")) }
      format.rss  { render "feeds/index", layout: false }
    end
  end

  # GET /feeds/global (all recent piles from published categories)
  def global
    @piles = recent_piles_from_published_categories
    respond_to do |format|
      format.json { render json: feed_json(@piles, t("feeds.feed.latest_piles")) }
      format.xml  { render xml: feed_xml(@piles, t("feeds.feed.latest_piles")) }
      format.rss  { render "feeds/index", layout: false }
    end
  end

  # GET /feeds/category/:id (category-specific feed)
  def category
    @category = Category.accessible_by(guest_ability).friendly.find(params[:id])
    @piles = @category.piles.accessible_by(guest_ability).includes(:category, :user).recent(50)
    respond_to do |format|
      format.json { render json: feed_json(@piles, t("feeds.feed.latest_in", category: @category.name)) }
      format.xml  { render xml: feed_xml(@piles, t("feeds.feed.latest_in", category: @category.name)) }
      format.rss  { render "feeds/index", layout: false }
    end
  end

  private

  # Feeds are cached publicly, so they hold what a guest may read, whoever asks.
  def guest_ability
    @guest_ability ||= Ability.new(nil)
  end

  def recent_piles_from_published_categories
    Pile.accessible_by(guest_ability)
        .includes(:category, :user)
        .order(piles: { created_at: :desc })
        .limit(50)
  end

  def feed_json(piles, title)
    {
      feed: {
        title: title,
        description: t("feeds.feed.description"),
        updated: piles.maximum(:updated_at)&.iso8601,
        entries: piles.map { |pile| feed_entry_json(pile) },
      },
    }
  end

  def feed_xml(piles, title)
    {
      title: title,
      description: t("feeds.feed.description"),
      updated: piles.maximum(:updated_at)&.iso8601,
      entries: piles.map { |pile| feed_entry_xml(pile) },
    }.to_xml(root: "feed", skip_types: true)
  end

  def feed_entry_json(pile)
    {
      title: pile.name,
      description: pile.description || t("feeds.feed.no_description"),
      link: category_pile_url(pile.category, pile),
      published: pile.created_at.iso8601,
      updated: pile.updated_at.iso8601,
      author: pile.user.display_name,
      category: pile.category.name,
      id: pile.id,
      cards_count: pile.cards_count,
    }
  end

  def feed_entry_xml(pile)
    {
      title: pile.name,
      description: pile.description || t("feeds.feed.no_description"),
      link: category_pile_url(pile.category, pile),
      published: pile.created_at.iso8601,
      updated: pile.updated_at.iso8601,
      author: pile.user.display_name,
      category: pile.category.name,
      id: pile.id,
      cards_count: pile.cards_count,
    }
  end
end
