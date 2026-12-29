# frozen_string_literal: true

# Loads the made-up sample in db/seeds/sample, for a new clone and for the tests. It replaces what is in the database.
# The real data comes from the old site instead: see lib/old_site_import.rb.
module SampleSeeder
  DIRECTORY = Rails.root.join("db", "seeds", "sample")

  # Dependency order: a table comes after the tables it refers to. Tables without a file are only emptied.
  TABLES = %w[
    category_types roles categories users user_roles user_preferences piles cards action_text_rich_texts
    user_learnings card_reviews friendly_id_slugs active_storage_blobs active_storage_attachments
    active_storage_variant_records sessions
  ].freeze

  SEARCHABLE_MODELS = %w[CategoryType Category Pile Card].freeze

  # All or nothing: an error leaves the database as it was.
  def self.run(directory = DIRECTORY)
    ApplicationRecord.transaction(requires_new: true) do
      clear
      TABLES.each { |table| load_table(table, Pathname(directory).join("#{table}.yml")) }
      # Rows are inserted with SQL, which skips the callbacks that keep the full-text indexes up to date.
      SEARCHABLE_MODELS.each { |name| name.constantize.reindex_all }
      set_admin_password
    end
  end

  # Children go before their parents, or the foreign keys refuse.
  def self.clear
    TABLES.reverse_each { |table| connection.execute("DELETE FROM #{table}") }
  end

  def self.load_table(table, file)
    return unless file.exist?

    YAML.safe_load_file(file, permitted_classes: [ Time ]).each { |row| connection.insert_fixture(row, table) }
  end

  # The sample has no passwords. Set SEED_ADMIN_PASSWORD to be able to sign in as the admin.
  def self.set_admin_password
    password = ENV.fetch("SEED_ADMIN_PASSWORD", nil)
    return if password.blank?

    User.find_by!(email: "admin@irecall.dk").update!(password: password)
  end

  def self.connection
    ApplicationRecord.connection
  end
end
