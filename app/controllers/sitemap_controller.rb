# frozen_string_literal: true

# Serves /sitemap.xml: every page a guest can read, built on request and cached for an hour.
# Generating it on demand needs no scheduled job and no file on disk, so it works in a container that
# is rebuilt on every deploy. A sitemap file may hold 50,000 URLs; above that, switch to a sitemap index.
class SitemapController < ApplicationController
  layout false

  MAX_URLS = 50_000
  CACHE_TTL = 1.hour

  def sitemap
    expires_in CACHE_TTL, public: true
    render xml: Rails.cache.fetch("sitemap/xml", expires_in: CACHE_TTL) { build_xml }
  end

  # One cached file serves everyone, so a visitor's ?locale= must not end up in its addresses.
  def default_url_options = {}

  private

  def build_xml
    @entries = sitemap_entries.first(MAX_URLS)
    render_to_string(:sitemap, formats: :xml)
  end

  # [url, last modified] pairs. Guest abilities decide what is public, so the sitemap never lists
  # something the site would not show to an anonymous visitor.
  def sitemap_entries
    guest = Ability.new(nil)
    categories = Category.accessible_by(guest).order(:name).to_a
    piles = Pile.accessible_by(guest).preload(:category).order(updated_at: :desc).to_a
    cards = Card.accessible_by(guest).preload(pile: :category).order(updated_at: :desc).to_a

    [ [ site_url(root_path), nil ], [ site_url(categories_path), categories.map(&:updated_at).max ] ] +
      categories.map { |category| [ site_url(category_path(category)), category.updated_at ] } +
      piles.map { |pile| [ site_url(category_pile_path(pile.category, pile)), pile.updated_at ] } +
      cards.map { |card| [ site_url(category_pile_card_path(card.pile.category, card.pile, card)), card.updated_at ] }
  end

  # The configured public address, not the Host header, so a forged header cannot poison the cached file.
  def site_url(path)
    "#{RobotsConfig.site_url}#{path}"
  end
end
