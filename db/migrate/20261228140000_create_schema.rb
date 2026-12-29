# frozen_string_literal: true

# The whole database as it was on 28 December 2026, in place of the migrations that led there. It has the number of
# the last of them, so a database that ran those skips this one.
#
# Ids are integers: SQLite's FTS5 search index is joined on rowid,
# and friendly_id slugs, not ids, appear in URLs.
class CreateSchema < ActiveRecord::Migration[8.1]
  LEGACY_TIME = "2007-03-18 10:00:00"

  def change
    create_table :users do |t|
      t.string :email, null: false
      t.string :title, null: false
      t.string :name, null: false
      t.boolean :admin, default: false
      t.string :remember_token
      t.datetime :remember_token_expires_at
      t.string :encrypted_password, default: "", null: false
      t.string :confirmation_token
      t.datetime :confirmed_at
      t.datetime :confirmation_sent_at
      t.string :unconfirmed_email
      t.integer :failed_attempts, default: 0, null: false
      t.string :unlock_token
      t.datetime :locked_at
      t.integer :sign_in_count, default: 0, null: false
      t.datetime :current_sign_in_at
      t.datetime :last_sign_in_at
      t.string :current_sign_in_ip
      t.string :last_sign_in_ip
      t.string :reset_password_token
      t.datetime :reset_password_sent_at
      t.datetime :remember_created_at
      t.string :provider
      t.string :uid
      t.integer :piles_count, default: 0, null: false
      t.integer :cards_count, default: 0, null: false
      t.timestamps null: true
      # The language the user chose; nil means "follow the browser".
      t.string :locale
      t.string :slug
      t.index :cards_count
      t.index :confirmation_token, unique: true
      t.index :piles_count
      t.index [ :provider, :uid ], unique: true
      t.index :reset_password_token, unique: true
      t.index :slug, unique: true
      t.index :unlock_token, unique: true
    end

    create_table :roles do |t|
      t.string :name, null: false
      t.text :description
      t.integer :hierarchy, default: 0
      t.timestamps
      t.index :name, unique: true
    end

    create_table :user_roles do |t|
      t.references :user, null: false, foreign_key: true
      t.references :role, null: false, foreign_key: true
      t.timestamps
      t.index [ :user_id, :role_id ], unique: true
    end

    create_table :category_types do |t|
      t.string :name, null: false
      t.string :slug
      t.boolean :published, default: false, null: false
      t.integer :categories_count, default: 0, null: false
      t.integer :piles_count, default: 0, null: false
      t.integer :cards_count, default: 0, null: false
      t.datetime :created_at, default: LEGACY_TIME, null: false
      t.datetime :updated_at, default: LEGACY_TIME, null: false
      t.index :name, unique: true
      t.index :slug, unique: true
      t.index :published
      t.index :categories_count
      t.index :piles_count
      t.index :cards_count
      t.index :created_at
      t.index :updated_at
    end

    create_table :categories do |t|
      t.string :name, null: false
      t.string :slug
      t.references :category_type, foreign_key: true
      t.boolean :published, default: false, null: false
      t.integer :piles_count, default: 0, null: false
      t.integer :cards_count, default: 0, null: false
      t.datetime :created_at, default: LEGACY_TIME, null: false
      t.datetime :updated_at, default: LEGACY_TIME, null: false
      t.index :name
      t.index [ :category_type_id, :slug ], unique: true
      t.index :published
      t.index :piles_count
      t.index :cards_count
      t.index :created_at
      t.index :updated_at
    end

    create_table :piles do |t|
      t.string :name, null: false
      t.string :slug
      t.references :user, null: false
      t.references :category, foreign_key: true
      t.text :description
      t.integer :popularity, default: 1
      t.boolean :published, default: false, null: false
      t.integer :cards_count, default: 0, null: false
      t.timestamps null: true
      t.index :name
      t.index :published
      t.index :cards_count
      t.index [ :user_id, :slug ], unique: true
      t.index "category_id, lower(name)", unique: true, name: "unique_pile_name_per_category"
    end

    create_table :cards do |t|
      t.string :head, null: false
      t.string :slug
      t.text :note
      t.references :pile, foreign_key: true
      t.integer :position
      t.boolean :published, default: false, null: false
      t.timestamps null: true
      t.index :head
      t.index :published
      t.index [ :pile_id, :slug ], unique: true
      t.index "pile_id, lower(head)", unique: true, name: "unique_card_head_per_pile"
    end

    create_table :action_text_rich_texts do |t|
      t.string :name, null: false
      t.text :body
      t.references :record, null: false, polymorphic: true, index: false
      t.timestamps
      t.index [ :record_type, :record_id, :name ], name: "index_action_text_rich_texts_uniqueness", unique: true
    end

    create_table :active_storage_blobs do |t|
      t.string :key, null: false # NOSONAR - the column name belongs to Active Storage and cannot change
      t.string :filename, null: false
      t.string :content_type
      t.text :metadata
      t.string :service_name, null: false
      t.bigint :byte_size, null: false
      t.string :checksum
      t.datetime :created_at, null: false
      t.index :key, unique: true # NOSONAR - the column name belongs to Active Storage and cannot change
    end

    create_table :active_storage_attachments do |t|
      t.string :name, null: false
      t.references :record, null: false, polymorphic: true, index: false
      t.references :blob, null: false, foreign_key: { to_table: :active_storage_blobs }
      t.datetime :created_at, null: false
      t.index [ :record_type, :record_id, :name, :blob_id ], name: "index_active_storage_attachments_uniqueness", unique: true
    end

    create_table :active_storage_variant_records do |t|
      t.belongs_to :blob, null: false, index: false, foreign_key: { to_table: :active_storage_blobs }
      t.string :variation_digest, null: false
      t.index [ :blob_id, :variation_digest ], name: "index_active_storage_variant_records_uniqueness", unique: true
    end

    create_table :friendly_id_slugs do |t|
      t.string :slug, null: false
      t.integer :sluggable_id, null: false
      t.string :sluggable_type, limit: 50
      t.string :scope
      t.datetime :created_at
      t.index [ :slug, :sluggable_type, :scope ], unique: true
      t.index [ :sluggable_type, :sluggable_id ]
    end

    create_table :sessions do |t|
      t.string :session_id, null: false
      t.text :data
      t.datetime :updated_at, null: false
      t.index :session_id
      t.index :updated_at
    end

    create_table :user_learnings do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.references :card, null: false, foreign_key: true
      t.datetime :last_learned_at, null: false
      t.integer :rating, default: 3, null: false
      t.integer :times_studied, default: 0, null: false
      t.integer :correct_count, default: 0, null: false
      t.integer :incorrect_count, default: 0, null: false
      t.integer :streak, default: 0, null: false
      t.datetime :next_review_at
      t.timestamps
      # The memory state that FSRS needs.
      t.integer :state, default: 0, null: false
      t.float :stability, default: 0.0, null: false
      t.float :difficulty, default: 0.0, null: false
      t.integer :learning_step, default: 0, null: false
      t.integer :scheduled_days, default: 0, null: false
      t.integer :lapses, default: 0, null: false
      t.index [ :user_id, :card_id ], unique: true
      t.index [ :user_id, :last_learned_at ]
      t.index [ :user_id, :next_review_at ]
      t.index [ :user_id, :rating ]
      t.check_constraint "correct_count >= 0", name: "correct_count_positive"
      t.check_constraint "incorrect_count >= 0", name: "incorrect_count_positive"
      # Again (1), Hard (2), Good (3), Easy (4)
      t.check_constraint "rating >= 1 AND rating <= 4", name: "rating_range"
      t.check_constraint "state >= 0 AND state <= 3", name: "state_range"
      t.check_constraint "times_studied >= 0", name: "times_studied_positive"
    end

    # A log of every review.
    create_table :card_reviews do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.references :card, null: false, foreign_key: true
      t.integer :rating, null: false
      t.integer :state, null: false
      t.integer :elapsed_days, null: false
      t.integer :scheduled_days, null: false
      t.datetime :reviewed_at, null: false
      t.index [ :user_id, :card_id, :reviewed_at ]
      t.check_constraint "rating >= 1 AND rating <= 4", name: "card_reviews_rating_range"
    end

    create_table :user_preferences do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.integer :default_interval_days, default: 1, null: false
      t.integer :cards_per_session, default: 20, null: false
      t.boolean :auto_advance, default: true, null: false
      t.string :theme, default: "light", null: false
      t.string :language, default: "en", null: false
      t.timestamps
      # Overrides the standard FSRS-6 weights; nil means the standard ones.
      t.json :fsrs_weights
      t.check_constraint "cards_per_session >= 1 AND cards_per_session <= 100", name: "cards_per_session_range"
      t.check_constraint "default_interval_days >= 1", name: "default_interval_days_positive"
    end

    # Settings an admin changes while the site runs. One row.
    create_table :site_settings do |t|
      t.boolean :allow_signups, default: true, null: false
      t.timestamps
    end

    create_table :yjit_stats do |t|
      t.bigint :inline_code_size
      t.bigint :outlined_code_size
      t.bigint :compiled_iseq_count
      t.bigint :compiled_block_count
      t.bigint :invalidation_count
      t.float :ratio_in_yjit
      t.bigint :code_gc_count
      t.bigint :live_page_count
      t.bigint :freed_page_count
      t.bigint :code_region_size
      t.bigint :inline_code_iseq_count
      t.bigint :outlined_code_iseq_count
      t.json :full_stats
      t.string :ruby_version
      t.string :yjit_version
      t.string :environment
      t.timestamps
      t.index :created_at
      t.index :environment
      t.index [ :environment, :created_at ]
    end

    # FTS5 indexes, kept in step with the models by activerecord-searchable. unicode61 folds the case of every
    # letter (æ, ø, å included), and queries match word prefixes.
    {
      category_type_search_index: %w[name],
      category_search_index: %w[name],
      pile_search_index: %w[name description],
      card_search_index: %w[head front back],
    }.each do |table, columns|
      create_virtual_table table, :fts5, [ *columns, "tokenize='unicode61 remove_diacritics 0'" ]
    end
  end
end
