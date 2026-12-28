# frozen_string_literal: true

# Makes the database that the live site starts with from this one (bin/rails db:dump_for_production). It keeps
# everything the users have, and leaves out what belongs to this machine. Nobody has a password in the copy, the
# administrator included: everyone chooses one through "Forgot your password?".
class ProductionCopy
  EMPTIED_TABLES = %w[api_keys sessions].freeze
  CLEARED_USER_COLUMNS = {
    "encrypted_password" => "''",
    "failed_attempts" => "0",
    # Two-step sign-in secrets are encrypted with this machine's key, so the live site could not read them.
    "otp_required_for_login" => "0",
    **%w[
      remember_token remember_token_expires_at remember_created_at reset_password_token reset_password_sent_at
      confirmation_token unlock_token locked_at current_sign_in_ip last_sign_in_ip otp_secret consumed_timestep otp_backup_codes
    ].index_with("NULL"),
  }.freeze
  COUNTED_TABLES = %w[users categories piles cards].freeze

  # Writes the copy to a new file.
  # @return [Hash{String => Integer}] how many rows there are of each kind
  def self.call(to:)
    DatabaseCopy.create(to) do |database|
      EMPTIED_TABLES.each { |table| database.execute("DELETE FROM #{table}") }
      database.execute("UPDATE users SET #{CLEARED_USER_COLUMNS.map { |column, value| "#{column} = #{value}" }.join(', ')}")
      # Rails uses this to refuse commands that would destroy the live data.
      database.execute("UPDATE ar_internal_metadata SET value = 'production' WHERE key = 'environment'")

      (COUNTED_TABLES + %w[active_storage_blobs]).index_with { |table| database.get_first_value("SELECT COUNT(*) FROM #{table}") }
    end
  end
end
