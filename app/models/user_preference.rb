# frozen_string_literal: true

# == Schema Information
# Schema version: 20261228211000
#
# Table name: user_preferences
# Database name: primary
#
#  id                :integer          not null, primary key
#  cards_per_session :integer          default(20), not null
#  fsrs_weights      :json
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  user_id           :integer          not null
#
# Indexes
#
#  index_user_preferences_on_user_id  (user_id) UNIQUE
#
# Foreign Keys
#
#  user_id  (user_id => users.id)
#
class UserPreference < ApplicationRecord
  FSRS_WEIGHT_COUNT = FsrsScheduler::DEFAULT_WEIGHTS.size

  belongs_to :user

  # Validations
  validates :user, uniqueness: true
  validates :cards_per_session, presence: true,
                                numericality: { greater_than_or_equal_to: 1, less_than_or_equal_to: 100 }
  validate :fsrs_weights_are_valid

  # Callbacks
  after_initialize :set_defaults, if: :new_record?

  # Accepts a comma-separated list from the account form as well as an array.
  def fsrs_weights=(value)
    super(parse_fsrs_weights(value))
  end

  private

  def parse_fsrs_weights(value)
    return value unless value.is_a?(String)
    return nil if value.strip.empty?

    value.strip.split(/[\s,]+/).map do |token|
      Float(token)
    rescue ArgumentError
      token
    end
  end

  def fsrs_weights_are_valid
    return if fsrs_weights.nil?

    valid = fsrs_weights.is_a?(Array) && fsrs_weights.size == FSRS_WEIGHT_COUNT &&
            fsrs_weights.all? { |weight| weight.is_a?(Numeric) && weight.finite? }
    errors.add(:fsrs_weights, I18n.t("errors.user_preference.invalid_fsrs_weights")) unless valid
  end

  def set_defaults
    self.cards_per_session ||= 20
  end
end
