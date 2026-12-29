# frozen_string_literal: true

# == Schema Information
# Schema version: 20261228203838
#
# Table name: users
# Database name: primary
#
#  id                        :integer          not null, primary key
#  admin                     :boolean          default(FALSE)
#  cards_count               :integer          default(0), not null
#  confirmation_sent_at      :datetime
#  confirmation_token        :string
#  confirmed_at              :datetime
#  consumed_timestep         :integer
#  current_sign_in_at        :datetime
#  current_sign_in_ip        :string
#  email                     :string           not null
#  encrypted_password        :string           default(""), not null
#  failed_attempts           :integer          default(0), not null
#  last_sign_in_at           :datetime
#  last_sign_in_ip           :string
#  locale                    :string
#  locked_at                 :datetime
#  name                      :string           not null
#  otp_backup_codes          :text
#  otp_required_for_login    :boolean          default(FALSE), not null
#  otp_secret                :string
#  piles_count               :integer          default(0), not null
#  provider                  :string
#  remember_created_at       :datetime
#  remember_token            :string
#  remember_token_expires_at :datetime
#  reset_password_sent_at    :datetime
#  reset_password_token      :string
#  sign_in_count             :integer          default(0), not null
#  slug                      :string
#  title                     :string           not null
#  uid                       :string
#  unconfirmed_email         :string
#  unlock_token              :string
#  created_at                :datetime
#  updated_at                :datetime
#
# Indexes
#
#  index_users_on_cards_count           (cards_count)
#  index_users_on_confirmation_token    (confirmation_token) UNIQUE
#  index_users_on_email                 (email) UNIQUE
#  index_users_on_piles_count           (piles_count)
#  index_users_on_provider_and_uid      (provider,uid) UNIQUE
#  index_users_on_reset_password_token  (reset_password_token) UNIQUE
#  index_users_on_slug                  (slug) UNIQUE
#  index_users_on_unlock_token          (unlock_token) UNIQUE
#
class User < ApplicationRecord
  extend FriendlyId
  friendly_id :name, use: :slugged

  devise :two_factor_authenticatable, :registerable, :recoverable,
         :rememberable, :validatable, :confirmable, :lockable, :trackable

  # Backup codes, without the gem's own sign-in strategy: that one would count every ordinary sign-in as a failed
  # attempt. They are accepted below, where the code from the app is.
  include Devise::Models::TwoFactorBackupable

  serialize :otp_backup_codes, coder: JSON, type: Array

  has_many :piles, dependent: :destroy
  has_many :cards, through: :piles
  has_many :user_roles, dependent: :destroy
  has_many :roles, through: :user_roles
  has_many :user_learnings, dependent: :destroy
  has_many :card_reviews, dependent: :delete_all
  has_many :learned_cards, through: :user_learnings, source: :card
  has_one :user_preference, dependent: :destroy

  validates :name, presence: true, length: { maximum: 100 }
  validates :title, presence: true, length: { maximum: 100 }
  validates :email, length: { maximum: 255 }
  # nil means "follow the browser's language".
  before_validation { self.locale = nil if locale.blank? }
  validates :locale, inclusion: { in: ->(_) { I18n.available_locales.map(&:to_s) } }, allow_nil: true

  scope :confirmed, -> { where.not(confirmed_at: nil) }

  # How long a new account has to confirm its email address.
  CONFIRMATION_DEADLINE = 31.days

  # Run daily (config/recurring.yml). An account that owns a pile, or an admin, is never removed.
  def self.delete_unconfirmed
    where(confirmed_at: nil, created_at: ...CONFIRMATION_DEADLINE.ago).where.missing(:piles)
      .find_each { |user| user.destroy unless user.admin? }
  end

  # The top lists are public, so they count only the piles and cards that everyone can see.
  def self.top_card_creators(limit = 5)
    guest = Ability.new(nil)
    counts = Card.where(id: Card.accessible_by(guest).select(:id)).joins(:pile).group("piles.user_id").count
    top_creators(counts, limit) do |user, count|
      { user: user, cards_count: count, top_piles: user.piles.accessible_by(guest).order(cards_count: :desc, popularity: :desc).limit(3).to_a }
    end
  end

  def self.top_pile_creators(limit = 5)
    guest = Ability.new(nil)
    popularity = Pile.where(id: Pile.accessible_by(guest).select(:id)).group(:user_id).sum(:popularity)
    top_creators(popularity, limit) do |user, total|
      { user: user, total_popularity: total, top_piles: user.piles.accessible_by(guest).order(popularity: :desc, cards_count: :desc).limit(3).to_a }
    end
  end

  def self.top_creators(totals_by_user_id, limit)
    totals = totals_by_user_id.sort_by { |user_id, total| [ -total, user_id ] }.first(limit)
    users = where(id: totals.map(&:first)).index_by(&:id)
    totals.map { |user_id, total| yield users.fetch(user_id), total }
  end
  private_class_method :top_creators

  def validate_and_consume_otp!(code, options = {})
    code = code.to_s.delete(" ")
    # The app's codes have six digits; only something longer can be a backup code, and comparing those is slow.
    super(code, options) || (code.length > 6 && invalidate_otp_backup_code!(code))
  end

  def disable_two_factor!
    update_columns(otp_required_for_login: false, otp_secret: nil, consumed_timestep: nil, otp_backup_codes: nil)
  end

  def display_name
    name.presence || email
  end

  def preference
    user_preference || create_user_preference!
  end

  def has_role?(role_name)
    roles.exists?([ "unicode_lower(name) = ?", role_name.to_s.downcase ])
  end

  def admin?
    self[:admin] || has_role?(:admin)
  end

  # Counts the role, not the admin column: only the role opens the admin area (see Ability).
  def last_admin?
    has_role?(:admin) && User.joins(:roles).where("unicode_lower(roles.name) = 'admin'").distinct.count == 1
  end

  def owns?(resource)
    return true if admin?

    case resource
    when Pile
      resource.user_id == id
    when Card
      resource.pile&.user_id == id
    else
      false
    end
  end
  # Devise calls this to send its emails. See AccountMailJob.
  def send_devise_notification(notification, *args)
    devise_mailer.public_send(notification, self, *args).deliver_later
  end
end
