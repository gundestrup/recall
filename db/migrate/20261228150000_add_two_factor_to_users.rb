# frozen_string_literal: true

# Optional two-step sign-in with a code from an app.
class AddTwoFactorToUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.string :otp_secret
      t.integer :consumed_timestep
      t.boolean :otp_required_for_login, default: false, null: false
      t.text :otp_backup_codes
    end
  end
end
