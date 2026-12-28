# == Schema Information
# Schema version: 20261215000000
#
# Table name: category_types
# Database name: primary
#
#  id               :integer          not null, primary key
#  cards_count      :integer          default(0), not null
#  categories_count :integer          default(0), not null
#  name             :string           not null
#  piles_count      :integer          default(0), not null
#  published        :boolean          default(FALSE), not null
#  slug             :string
#  created_at       :datetime         default(2007-03-18 10:00:00.000000000 UTC +00:00), not null
#  updated_at       :datetime         default(2007-03-18 10:00:00.000000000 UTC +00:00), not null
#
# Indexes
#
#  index_category_types_on_cards_count       (cards_count)
#  index_category_types_on_categories_count  (categories_count)
#  index_category_types_on_created_at        (created_at)
#  index_category_types_on_name              (name) UNIQUE
#  index_category_types_on_piles_count       (piles_count)
#  index_category_types_on_published         (published)
#  index_category_types_on_slug              (slug) UNIQUE
#  index_category_types_on_updated_at        (updated_at)
#
class CategoryType < ApplicationRecord
  include RealtimeBroadcastable
  include Searchable
  include Timestampable

  extend FriendlyId
  friendly_id :name, use: :slugged

  has_many :categories, class_name: "Category", foreign_key: "category_type_id", dependent: :destroy

  validates :name, presence: true, uniqueness: true, length: { maximum: 100 }

  searchable do
    field :name
  end

  # Scopes
  scope :alphabetical, -> { order(name: :asc) }

  # Instance methods
  def category_count
    categories.count
  end

  def toggle_published!
    update!(published: !published)
  end

  private

  # Only admins see category types, published or not, so unpublishing one keeps it on their list.
  def realtime_broadcast_operations(event)
    stream = [ :admin, :category_types ]

    case event
    when :create
      operations_for(stream, :append)
    when :update
      operations_for(stream, :replace)
    when :destroy
      [ { stream: stream, action: :remove } ]
    end
  end

  def operations_for(stream, action)
    [ { stream: stream, action: action } ]
  end

  def realtime_broadcast_partial = "category_types/category_type_row"
  def realtime_broadcast_target = "category-types-list"
  def realtime_broadcast_locals = { category_type: self, can_manage: true }
end
