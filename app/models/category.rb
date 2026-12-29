# frozen_string_literal: true

# == Schema Information
# Schema version: 20261215000000
#
# Table name: categories
# Database name: primary
#
#  id               :integer          not null, primary key
#  cards_count      :integer          default(0), not null
#  name             :string           not null
#  piles_count      :integer          default(0), not null
#  published        :boolean          default(FALSE), not null
#  slug             :string
#  created_at       :datetime         default(2007-03-18 10:00:00.000000000 UTC +00:00), not null
#  updated_at       :datetime         default(2007-03-18 10:00:00.000000000 UTC +00:00), not null
#  category_type_id :integer
#
# Indexes
#
#  index_categories_on_cards_count                (cards_count)
#  index_categories_on_category_type_id           (category_type_id)
#  index_categories_on_category_type_id_and_slug  (category_type_id,slug) UNIQUE
#  index_categories_on_created_at                 (created_at)
#  index_categories_on_name                       (name)
#  index_categories_on_piles_count                (piles_count)
#  index_categories_on_published                  (published)
#  index_categories_on_updated_at                 (updated_at)
#
# Foreign Keys
#
#  category_type_id  (category_type_id => category_types.id)
#
class Category < ApplicationRecord
  include Searchable
  include Timestampable
  include RealtimeBroadcastable

  extend FriendlyId
  friendly_id :name, use: :slugged

  belongs_to :category_type
  has_many :piles, dependent: :destroy
  has_many :cards, through: :piles

  counter_culture :category_type, column_name: "categories_count"

  searchable do
    field :name
  end

  validates :name, presence: true, uniqueness: true, length: { maximum: 100 }

  after_update :move_counts_to_new_type, if: :saved_change_to_category_type_id?

  scope :alphabetical, -> { order(name: :asc) }
  scope :published, -> { where(published: true) }

  def pile_count
    piles_count
  end

  def card_count
    cards_count
  end

  def popular_piles(limit = 5)
    piles.order(popularity: :desc, created_at: :desc).limit(limit)
  end

  def public?
    published? && category_type&.published?
  end

  def private?
    !public?
  end

  def toggle_published!
    update!(published: !published)
  end

  private

  # counter_culture moves only categories_count: piles and cards are counted again when they change themselves.
  def move_counts_to_new_type
    counts = { piles_count: piles.count, cards_count: cards.count }
    CategoryType.update_counters(category_type_id_before_last_save, counts.transform_values(&:-@))
    CategoryType.update_counters(category_type_id, counts)
  end

  def realtime_broadcast_operations(event)
    admin_action = { create: :append, update: :replace, destroy: :remove }.fetch(event)
    operations = [ { stream: [ :admin, :categories ], action: admin_action } ]
    public_action = realtime_public_stream_action(event, was_public: public_before_last_update?)
    operations << { stream: [ :public, :categories ], action: public_action } if public_action
    operations
  end

  def public_before_last_update?
    published_before = saved_change_to_published? ? saved_change_to_published.first : published?
    type_id_before = saved_change_to_category_type_id? ? saved_change_to_category_type_id.first : category_type_id
    type_published_before = type_id_before == category_type_id ? category_type&.published? :
      CategoryType.where(id: type_id_before).pick(:published)

    published_before && type_published_before
  end

  def realtime_broadcast_partial = "categories/category_row"
  def realtime_broadcast_target = "categories-list"
  def realtime_broadcast_locals = { category: self }
end
