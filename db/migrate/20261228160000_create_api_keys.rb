# frozen_string_literal: true

# Keys for programs, made by an admin. Only a hash of each key is kept.
class CreateApiKeys < ActiveRecord::Migration[8.1]
  def change
    create_table :api_keys do |t|
      t.string :name, null: false
      t.string :token_digest, null: false, index: { unique: true }
      t.string :token_hint, null: false
      t.references :user, foreign_key: { on_delete: :nullify }
      t.datetime :last_used_at
      t.datetime :revoked_at
      t.timestamps
    end
  end
end
