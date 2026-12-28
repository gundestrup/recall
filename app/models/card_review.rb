# frozen_string_literal: true

# == Schema Information
# Schema version: 20261223000000
#
# Table name: card_reviews
# Database name: primary
#
#  id             :integer          not null, primary key
#  elapsed_days   :integer          not null
#  rating         :integer          not null
#  reviewed_at    :datetime         not null
#  scheduled_days :integer          not null
#  state          :integer          not null
#  card_id        :integer          not null
#  user_id        :integer          not null
#
# Indexes
#
#  index_card_reviews_on_card_id                              (card_id)
#  index_card_reviews_on_user_id_and_card_id_and_reviewed_at  (user_id,card_id,reviewed_at)
#
# Foreign Keys
#
#  card_id  (card_id => cards.id)
#  user_id  (user_id => users.id)
#
# One rating of one card. UserLearning only holds the latest state; this history is what FSRS needs to
# fit its parameters to a user, or to recalculate everything with another algorithm.
class CardReview < ApplicationRecord
  belongs_to :user
  belongs_to :card

  # The state the card was in when it was rated.
  enum :state, UserLearning.states, prefix: true

  validates :rating, inclusion: { in: UserLearning::RATINGS.values }
  validates :reviewed_at, presence: true
end
