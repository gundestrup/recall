require "test_helper"

# == Schema Information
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
class UserTest < ActiveSupport::TestCase
  test "admin access recognizes the boolean flag and admin role" do
    assert users(:one).admin?
    refute users(:two).admin?

    user = users(:two)
    user.roles << roles(:admin)

    assert user.reload.admin?
  end

  test "display name falls back to email when name is missing" do
    user = users(:two)
    user.name = nil

    assert_equal user.email, user.display_name
  end

  test "ownership follows a user's piles and cards" do
    user = users(:two)

    assert user.owns?(piles(:two))
    refute user.owns?(piles(:one))
    assert user.owns?(cards(:two))
  end

  test "passwords must be at least 12 characters" do
    user = users(:two)
    user.password = user.password_confirmation = "12345678901"

    assert_not user.valid?
    assert_includes user.errors[:password], "is too short (minimum is 12 characters)"

    user.password = user.password_confirmation = "123456789012"
    assert user.valid?
  end
end
