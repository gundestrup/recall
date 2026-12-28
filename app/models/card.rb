# frozen_string_literal: true

# == Schema Information
# Schema version: 20261215000000
#
# Table name: cards
# Database name: primary
#
#  id         :integer          not null, primary key
#  head       :string           not null
#  note       :text
#  position   :integer
#  published  :boolean          default(FALSE), not null
#  slug       :string
#  created_at :datetime
#  updated_at :datetime
#  pile_id    :integer
#
# Indexes
#
#  index_cards_on_head              (head)
#  index_cards_on_pile_id           (pile_id)
#  index_cards_on_pile_id_and_slug  (pile_id,slug) UNIQUE
#  index_cards_on_published         (published)
#  unique_card_head_per_pile        (pile_id, lower(head)) UNIQUE
#
# Foreign Keys
#
#  pile_id  (pile_id => piles.id)
#
class Card < ApplicationRecord
  include Searchable
  include Timestampable
  include RealtimeBroadcastable

  extend FriendlyId
  friendly_id :head, use: :slugged

  belongs_to :pile
  has_many :user_learnings, dependent: :destroy
  has_many :card_reviews, dependent: :delete_all
  has_many :learners, through: :user_learnings, source: :user

  has_rich_text :front
  has_rich_text :back

  searchable do
    field :head, weight: 3.0
    field :front, via: :front_text
    field :back, via: :back_text
  end

  positioned on: :pile

  counter_culture :pile, column_name: "cards_count"
  counter_culture [ :pile, :category ], column_name: "cards_count"
  counter_culture [ :pile, :category, :category_type ], column_name: "cards_count"
  counter_culture [ :pile, :user ], column_name: "cards_count"

  validates :head, presence: true, uniqueness: { scope: :pile_id, case_sensitive: false }
  # Some cards from the old site have a longer head. They can still be moved, published and edited as they are.
  validates :head, length: { maximum: 200 }, if: :head_changed?
  validates :note, length: { maximum: 2_000 }, allow_blank: true

  scope :published, -> { where(published: true) }
  scope :by_position, -> { order(position: :asc, id: :asc) }

  # Matches words in the head and the front and back text; fields narrows it. Every word must match.
  def self.search_by_rich_text(pattern, fields = [ :front, :back ])
    return all if pattern.blank?

    fields = Array(fields).map(&:to_sym) & %i[head front back]
    return none if fields.empty?

    search_text(pattern, fields)
  end

  # The text of the rich text fields, without HTML, for the search index.
  def front_text
    front.to_plain_text
  end

  def back_text
    back.to_plain_text
  end

  def owner
    pile&.user
  end
  alias_method :user, :owner

  def category_name
    pile&.category_name
  end

  def content_preview(length = 100)
    text = front&.to_plain_text.presence || back&.to_plain_text.to_s
    text.truncate(length)
  end

  def public?
    published? && pile&.public?
  end

  def private?
    !public?
  end

  def toggle_published!
    update!(published: !published)
  end

  private

  def realtime_broadcast_operations(event)
    owner_ability = Ability.new(owner)
    owner_buttons = { show_actions: owner_ability.can?(:update, pile), can_update: owner_ability.can?(:update, self) }
    admin_action = { create: :append, update: :replace, destroy: :remove }.fetch(event)
    operations = [
      { stream: [ owner, :cards ], action: admin_action, locals: owner_buttons },
      { stream: [ :admin, :cards ], action: admin_action, locals: { show_actions: true, can_update: true } },
    ]
    public_action = realtime_public_stream_action(event, was_public: public_before_last_update?)
    operations << { stream: [ :public, :cards ], action: public_action } if public_action
    operations
  end

  def public_before_last_update?
    published_before = saved_change_to_published? ? saved_change_to_published.first : published?
    pile_id_before = saved_change_to_pile_id? ? saved_change_to_pile_id.first : pile_id
    pile_public_before = pile_id_before == pile_id ? pile&.public? :
      Pile.find_by(id: pile_id_before)&.public?

    published_before && pile_public_before
  end

  def realtime_broadcast_partial = "cards/card_row"
  def realtime_broadcast_target = pile.cards_list_id
  def realtime_broadcast_locals = { card: self }
end
