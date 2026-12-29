# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_28_211000) do
  create_table "action_text_rich_texts", force: :cascade do |t|
    t.string "name", null: false
    t.text "body"
    t.string "record_type", null: false
    t.integer "record_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.integer "record_id", null: false
    t.integer "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.integer "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "api_keys", force: :cascade do |t|
    t.string "name", null: false
    t.string "token_digest", null: false
    t.string "token_hint", null: false
    t.integer "user_id"
    t.datetime "last_used_at"
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["token_digest"], name: "index_api_keys_on_token_digest", unique: true
    t.index ["user_id"], name: "index_api_keys_on_user_id"
  end

  create_table "card_reviews", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "card_id", null: false
    t.integer "rating", null: false
    t.integer "state", null: false
    t.integer "elapsed_days", null: false
    t.integer "scheduled_days", null: false
    t.datetime "reviewed_at", null: false
    t.index ["card_id"], name: "index_card_reviews_on_card_id"
    t.index ["user_id", "card_id", "reviewed_at"], name: "index_card_reviews_on_user_id_and_card_id_and_reviewed_at"
    t.check_constraint "rating >= 1 AND rating <= 4", name: "card_reviews_rating_range"
  end

  create_table "cards", force: :cascade do |t|
    t.string "head", null: false
    t.string "slug"
    t.text "note"
    t.integer "pile_id"
    t.integer "position"
    t.boolean "published", default: false, null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index "pile_id, lower(head)", name: "unique_card_head_per_pile", unique: true
    t.index ["head"], name: "index_cards_on_head"
    t.index ["pile_id", "slug"], name: "index_cards_on_pile_id_and_slug", unique: true
    t.index ["pile_id"], name: "index_cards_on_pile_id"
    t.index ["published"], name: "index_cards_on_published"
  end

  create_table "categories", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug"
    t.integer "category_type_id"
    t.boolean "published", default: false, null: false
    t.integer "piles_count", default: 0, null: false
    t.integer "cards_count", default: 0, null: false
    t.datetime "created_at", default: "2007-03-18 10:00:00", null: false
    t.datetime "updated_at", default: "2007-03-18 10:00:00", null: false
    t.index ["cards_count"], name: "index_categories_on_cards_count"
    t.index ["category_type_id", "slug"], name: "index_categories_on_category_type_id_and_slug", unique: true
    t.index ["category_type_id"], name: "index_categories_on_category_type_id"
    t.index ["created_at"], name: "index_categories_on_created_at"
    t.index ["name"], name: "index_categories_on_name"
    t.index ["piles_count"], name: "index_categories_on_piles_count"
    t.index ["published"], name: "index_categories_on_published"
    t.index ["updated_at"], name: "index_categories_on_updated_at"
  end

  create_table "category_types", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug"
    t.boolean "published", default: false, null: false
    t.integer "categories_count", default: 0, null: false
    t.integer "piles_count", default: 0, null: false
    t.integer "cards_count", default: 0, null: false
    t.datetime "created_at", default: "2007-03-18 10:00:00", null: false
    t.datetime "updated_at", default: "2007-03-18 10:00:00", null: false
    t.index ["cards_count"], name: "index_category_types_on_cards_count"
    t.index ["categories_count"], name: "index_category_types_on_categories_count"
    t.index ["created_at"], name: "index_category_types_on_created_at"
    t.index ["name"], name: "index_category_types_on_name", unique: true
    t.index ["piles_count"], name: "index_category_types_on_piles_count"
    t.index ["published"], name: "index_category_types_on_published"
    t.index ["slug"], name: "index_category_types_on_slug", unique: true
    t.index ["updated_at"], name: "index_category_types_on_updated_at"
  end

  create_table "friendly_id_slugs", force: :cascade do |t|
    t.string "slug", null: false
    t.integer "sluggable_id", null: false
    t.string "sluggable_type", limit: 50
    t.string "scope"
    t.datetime "created_at"
    t.index ["slug", "sluggable_type", "scope"], name: "index_friendly_id_slugs_on_slug_and_sluggable_type_and_scope", unique: true
    t.index ["sluggable_type", "sluggable_id"], name: "index_friendly_id_slugs_on_sluggable_type_and_sluggable_id"
  end

  create_table "piles", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug"
    t.integer "user_id", null: false
    t.integer "category_id"
    t.text "description"
    t.integer "popularity", default: 1
    t.boolean "published", default: false, null: false
    t.integer "cards_count", default: 0, null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index "category_id, lower(name)", name: "unique_pile_name_per_category", unique: true
    t.index ["cards_count"], name: "index_piles_on_cards_count"
    t.index ["category_id"], name: "index_piles_on_category_id"
    t.index ["name"], name: "index_piles_on_name"
    t.index ["published"], name: "index_piles_on_published"
    t.index ["user_id", "slug"], name: "index_piles_on_user_id_and_slug", unique: true
    t.index ["user_id"], name: "index_piles_on_user_id"
  end

  create_table "roles", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.integer "hierarchy", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_roles_on_name", unique: true
  end

  create_table "sessions", force: :cascade do |t|
    t.string "session_id", null: false
    t.text "data"
    t.datetime "updated_at", null: false
    t.index ["session_id"], name: "index_sessions_on_session_id"
    t.index ["updated_at"], name: "index_sessions_on_updated_at"
  end

  create_table "site_settings", force: :cascade do |t|
    t.boolean "allow_signups", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "user_learnings", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "card_id", null: false
    t.datetime "last_learned_at", null: false
    t.integer "rating", default: 3, null: false
    t.integer "times_studied", default: 0, null: false
    t.integer "correct_count", default: 0, null: false
    t.integer "incorrect_count", default: 0, null: false
    t.integer "streak", default: 0, null: false
    t.datetime "next_review_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "state", default: 0, null: false
    t.float "stability", default: 0.0, null: false
    t.float "difficulty", default: 0.0, null: false
    t.integer "learning_step", default: 0, null: false
    t.integer "scheduled_days", default: 0, null: false
    t.integer "lapses", default: 0, null: false
    t.index ["card_id"], name: "index_user_learnings_on_card_id"
    t.index ["user_id", "card_id"], name: "index_user_learnings_on_user_id_and_card_id", unique: true
    t.index ["user_id", "last_learned_at"], name: "index_user_learnings_on_user_id_and_last_learned_at"
    t.index ["user_id", "next_review_at"], name: "index_user_learnings_on_user_id_and_next_review_at"
    t.index ["user_id", "rating"], name: "index_user_learnings_on_user_id_and_rating"
    t.check_constraint "correct_count >= 0", name: "correct_count_positive"
    t.check_constraint "incorrect_count >= 0", name: "incorrect_count_positive"
    t.check_constraint "rating >= 1 AND rating <= 4", name: "rating_range"
    t.check_constraint "state >= 0 AND state <= 3", name: "state_range"
    t.check_constraint "times_studied >= 0", name: "times_studied_positive"
  end

  create_table "user_preferences", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "cards_per_session", default: 20, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.json "fsrs_weights"
    t.index ["user_id"], name: "index_user_preferences_on_user_id", unique: true
    t.check_constraint "cards_per_session >= 1 AND cards_per_session <= 100", name: "cards_per_session_range"
  end

  create_table "user_roles", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "role_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["role_id"], name: "index_user_roles_on_role_id"
    t.index ["user_id", "role_id"], name: "index_user_roles_on_user_id_and_role_id", unique: true
    t.index ["user_id"], name: "index_user_roles_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "title", null: false
    t.string "name", null: false
    t.boolean "admin", default: false
    t.string "remember_token"
    t.datetime "remember_token_expires_at"
    t.string "encrypted_password", default: "", null: false
    t.string "confirmation_token"
    t.datetime "confirmed_at"
    t.datetime "confirmation_sent_at"
    t.string "unconfirmed_email"
    t.integer "failed_attempts", default: 0, null: false
    t.string "unlock_token"
    t.datetime "locked_at"
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "current_sign_in_at"
    t.datetime "last_sign_in_at"
    t.string "current_sign_in_ip"
    t.string "last_sign_in_ip"
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.string "provider"
    t.string "uid"
    t.integer "piles_count", default: 0, null: false
    t.integer "cards_count", default: 0, null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "locale"
    t.string "slug"
    t.string "otp_secret"
    t.integer "consumed_timestep"
    t.boolean "otp_required_for_login", default: false, null: false
    t.text "otp_backup_codes"
    t.index ["cards_count"], name: "index_users_on_cards_count"
    t.index ["confirmation_token"], name: "index_users_on_confirmation_token", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["piles_count"], name: "index_users_on_piles_count"
    t.index ["provider", "uid"], name: "index_users_on_provider_and_uid", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["slug"], name: "index_users_on_slug", unique: true
    t.index ["unlock_token"], name: "index_users_on_unlock_token", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "api_keys", "users", on_delete: :nullify
  add_foreign_key "card_reviews", "cards"
  add_foreign_key "card_reviews", "users"
  add_foreign_key "cards", "piles"
  add_foreign_key "categories", "category_types"
  add_foreign_key "piles", "categories"
  add_foreign_key "user_learnings", "cards"
  add_foreign_key "user_learnings", "users"
  add_foreign_key "user_preferences", "users"
  add_foreign_key "user_roles", "roles"
  add_foreign_key "user_roles", "users"

  # Virtual tables defined in this database.
  # Note that virtual tables may not work with other database engines. Be careful if changing database.
  create_virtual_table "card_search_index", "fts5", ["head", "front", "back", "tokenize='unicode61 remove_diacritics 0'"]
  create_virtual_table "category_search_index", "fts5", ["name", "tokenize='unicode61 remove_diacritics 0'"]
  create_virtual_table "category_type_search_index", "fts5", ["name", "tokenize='unicode61 remove_diacritics 0'"]
  create_virtual_table "pile_search_index", "fts5", ["name", "description", "tokenize='unicode61 remove_diacritics 0'"]
end
