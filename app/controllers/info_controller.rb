# frozen_string_literal: true

class InfoController < ApplicationController
  cache_publicly only: %i[index getting_started learning about history license privacy statistics]

  def index
    stats = ApplicationRecord.frontpage_statistics
    @popular_piles = stats[:popular_piles]
    @latest_piles = stats[:recent_piles]

    respond_to do |format|
      format.html
      format.rss { render layout: false }
    end
  end

  def getting_started
  end

  def learning
    @daily_new_cards = current_user&.user_preference&.cards_per_session || UserPreference.column_defaults["cards_per_session"]
  end

  # The help page is now the last part of Getting started. Old links and bookmarks keep working.
  def help
    redirect_to getting_started_info_index_path(anchor: "icons-and-features"), status: :moved_permanently
  end

  def about
  end

  def history
  end

  def privacy
  end

  def license
    license_path = Rails.root.join("LICENSE")
    @license_content = File.exist?(license_path) ? File.read(license_path) : nil
  end

  def statistics
    stats = ApplicationRecord.detailed_statistics
    @total_categories = stats[:total_categories]
    @total_piles = stats[:total_piles]
    @total_cards = stats[:total_cards]
    @total_users = stats[:total_users]
    @popular_piles = stats[:popular_piles]
    @latest_piles = stats[:recent_piles]
    @latest_cards = stats[:recent_cards]
    @updated_cards = stats[:updated_cards]
    @top_card_creators = stats[:top_card_creators]
    @top_pile_creators = stats[:top_pile_creators]
  end

  def error404
    render_not_found
  end
end
