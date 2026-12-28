# frozen_string_literal: true

# == Schema Information
# Schema version: 20261215000000
#
# Table name: piles
# Database name: primary
#
#  id          :integer          not null, primary key
#  cards_count :integer          default(0), not null
#  description :text
#  name        :string           not null
#  popularity  :integer          default(1)
#  published   :boolean          default(FALSE), not null
#  slug        :string
#  created_at  :datetime
#  updated_at  :datetime
#  category_id :integer
#  user_id     :integer          not null
#
# Indexes
#
#  index_piles_on_cards_count       (cards_count)
#  index_piles_on_category_id       (category_id)
#  index_piles_on_name              (name)
#  index_piles_on_published         (published)
#  index_piles_on_user_id           (user_id)
#  index_piles_on_user_id_and_slug  (user_id,slug) UNIQUE
#  unique_pile_name_per_category    (category_id, lower(name)) UNIQUE
#
# Foreign Keys
#
#  category_id  (category_id => categories.id)
#
class Pile < ApplicationRecord
  include Ownable
  include Searchable
  include Timestampable
  include RealtimeBroadcastable

  extend FriendlyId
  friendly_id :name, use: :slugged

  belongs_to :category
  has_many :cards, -> { order(position: :asc, id: :asc) }, dependent: :destroy

  counter_culture :category, column_name: "piles_count"
  counter_culture :user, column_name: "piles_count"
  counter_culture [ :category, :category_type ], column_name: "piles_count"

  searchable do
    field :name, weight: 2.0
    field :description
  end

  validates :name, presence: true, length: { maximum: 100 }, uniqueness: { scope: :category_id, case_sensitive: false }
  validates :description, length: { maximum: 2_000 }, allow_blank: true
  validates :popularity, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  after_update :move_cards_count, if: :saved_change_to_category_id?

  scope :published, -> { where(published: true) }
  scope :popular_first, -> { order(popularity: :desc, created_at: :desc) }

  def self.popular(limit = 5)
    popular_first.limit(limit)
  end

  def category_name
    category&.name
  end

  def card_count
    cards_count
  end

  def public?
    published? && category&.public?
  end

  def private?
    !public?
  end

  # The id of the card list on the pile's page. Card streams carry every pile's cards, so each list needs its own.
  def cards_list_id
    "pile-#{id}-cards-list"
  end

  def toggle_published!
    update!(published: !published)
  end

  private

  # counter_culture counts a card again only when the card itself changes, so a pile that moves to another category
  # must take its cards along.
  def move_cards_count
    size = cards.count
    { category_id_before_last_save => -size, category_id => size }.each do |id, change|
      Category.update_counters(id, cards_count: change)
      CategoryType.update_counters(Category.where(id: id).select(:category_type_id), cards_count: change)
    end
  end

  def realtime_broadcast_operations(event)
    admin_action = { create: :append, update: :replace, destroy: :remove }.fetch(event)
    operations = [
      { stream: [ user, :piles ], action: admin_action },
      { stream: [ :admin, :piles ], action: admin_action },
    ]
    public_action = realtime_public_stream_action(event, was_public: public_before_last_update?)
    operations << { stream: [ :public, :piles ], action: public_action } if public_action
    operations
  end

  def public_before_last_update?
    published_before = saved_change_to_published? ? saved_change_to_published.first : published?
    category_id_before = saved_change_to_category_id? ? saved_change_to_category_id.first : category_id
    category_public_before = category_id_before == category_id ? category&.public? :
      Category.find_by(id: category_id_before)&.public?

    published_before && category_public_before
  end

  def realtime_broadcast_partial = "piles/pile_row"
  def realtime_broadcast_target = "piles-list"
  def realtime_broadcast_locals = { pile: self }
end
