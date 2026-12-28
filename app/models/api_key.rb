# frozen_string_literal: true

# A key that lets a program read, for the day an API or MCP server is opened. The key itself is shown once, when it
# is made; the database holds only its hash. See ApiKeyAuthentication.
# == Schema Information
# Schema version: 20261228160000
#
# Table name: api_keys
# Database name: primary
#
#  id           :integer          not null, primary key
#  last_used_at :datetime
#  name         :string           not null
#  revoked_at   :datetime
#  token_digest :string           not null
#  token_hint   :string           not null
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  user_id      :integer
#
# Indexes
#
#  index_api_keys_on_token_digest  (token_digest) UNIQUE
#  index_api_keys_on_user_id       (user_id)
#
# Foreign Keys
#
#  user_id  (user_id => users.id) ON DELETE => nullify
#
class ApiKey < ApplicationRecord
  PREFIX = "recall_"

  belongs_to :user, optional: true

  # Only set on the record that was just made.
  attr_reader :token

  validates :name, presence: true, length: { maximum: 100 }

  before_create :generate_token

  scope :active, -> { where(revoked_at: nil) }

  # The key is long and random, so a plain SHA-256 cannot be guessed backwards.
  def self.digest(token)
    Digest::SHA256.hexdigest(token)
  end

  # The key in use that this token belongs to, or nil.
  def self.authenticate(token)
    return unless token.to_s.start_with?(PREFIX)

    active.find_by(token_digest: digest(token))&.tap(&:used!)
  end

  def revoked?
    revoked_at.present?
  end

  def revoke!
    update!(revoked_at: Time.current) unless revoked?
  end

  # Written at most once a minute, so that a busy program does not write on every request.
  def used!
    update_columns(last_used_at: Time.current) if last_used_at.nil? || last_used_at < 1.minute.ago
  end

  private

  def generate_token
    @token = "#{PREFIX}#{SecureRandom.urlsafe_base64(32)}"
    self.token_digest = self.class.digest(@token)
    self.token_hint = @token.last(4)
  end
end
