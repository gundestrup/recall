# frozen_string_literal: true

# The keys that encrypt the two-step sign-in secrets come from SECRET_KEY_BASE, so there is nothing more to keep.
# A new SECRET_KEY_BASE makes the stored secrets unreadable: bin/rails db:disable_two_factor then lets a user in.
Rails.application.configure do
  key = ->(purpose) { Rails.application.key_generator.generate_key("active_record_encryption/#{purpose}", 32).unpack1("H*") }

  config.active_record.encryption.primary_key = key.call("primary")
  config.active_record.encryption.deterministic_key = key.call("deterministic")
  config.active_record.encryption.key_derivation_salt = key.call("salt")
end
