# frozen_string_literal: true

# Makes a copy of the database without personal data, for tests and demos (bin/rails db:dump_anonymized).
#
# The copy holds what a visitor can see without signing in, plus the learning history. The people are replaced:
# "Test Admin", "Test User 2" and so on. The texts of the categories, piles and cards that remain are not checked.
class DumpAnonymizer
  # Every other column of users gets its default value, so a new column is cleared until it is listed here.
  KEPT_USER_COLUMNS = %w[id admin piles_count cards_count locale confirmed_at created_at updated_at].freeze

  # A table in neither list stops the copy: decide first whether it holds personal data.
  EMPTIED_TABLES = %w[api_keys sessions friendly_id_slugs].freeze
  KEPT_TABLES = %w[
    schema_migrations ar_internal_metadata site_settings users roles user_roles user_preferences category_types categories piles cards
    action_text_rich_texts active_storage_blobs active_storage_attachments active_storage_variant_records
    user_learnings card_reviews
  ].freeze

  # In this order, so that what hangs on a removed record goes with it.
  REMOVE_PRIVATE_CONTENT = <<~SQL
    DELETE FROM category_types WHERE NOT published;
    DELETE FROM categories WHERE NOT published OR category_type_id IS NULL OR category_type_id NOT IN (SELECT id FROM category_types);
    DELETE FROM piles WHERE NOT published OR category_id IS NULL OR category_id NOT IN (SELECT id FROM categories);
    DELETE FROM cards WHERE NOT published OR pile_id IS NULL OR pile_id NOT IN (SELECT id FROM piles);
    DELETE FROM user_learnings WHERE card_id NOT IN (SELECT id FROM cards);
    DELETE FROM card_reviews WHERE card_id NOT IN (SELECT id FROM cards);
    DELETE FROM action_text_rich_texts WHERE record_type <> 'Card' OR record_id NOT IN (SELECT id FROM cards);
    DELETE FROM active_storage_attachments
      WHERE record_type <> 'ActionText::RichText' OR record_id NOT IN (SELECT id FROM action_text_rich_texts);
    DELETE FROM active_storage_blobs WHERE id NOT IN (SELECT blob_id FROM active_storage_attachments);
    DELETE FROM active_storage_variant_records WHERE blob_id NOT IN (SELECT id FROM active_storage_blobs);
    UPDATE active_storage_blobs SET filename = 'picture-' || id;
  SQL

  UPDATE_COUNTERS = <<~SQL
    UPDATE piles SET cards_count = (SELECT COUNT(*) FROM cards WHERE pile_id = piles.id);
    UPDATE categories SET
      piles_count = (SELECT COUNT(*) FROM piles WHERE category_id = categories.id),
      cards_count = (SELECT COALESCE(SUM(cards_count), 0) FROM piles WHERE category_id = categories.id);
    UPDATE category_types SET
      categories_count = (SELECT COUNT(*) FROM categories WHERE category_type_id = category_types.id),
      piles_count = (SELECT COALESCE(SUM(piles_count), 0) FROM categories WHERE category_type_id = category_types.id),
      cards_count = (SELECT COALESCE(SUM(cards_count), 0) FROM categories WHERE category_type_id = category_types.id);
    UPDATE users SET
      piles_count = (SELECT COUNT(*) FROM piles WHERE user_id = users.id),
      cards_count = (SELECT COALESCE(SUM(cards_count), 0) FROM piles WHERE user_id = users.id);
  SQL

  # Writes the copy to a new file and gives every user the same password.
  # @return [Hash{String => String}] name to email address, the administrators first
  def self.call(to:, password:)
    DatabaseCopy.create(to) { |database| new(database, password).anonymize }
  end

  def initialize(database, password)
    @database = database
    @encrypted_password = User.new(password: password).encrypted_password
  end

  def anonymize
    check_tables
    EMPTIED_TABLES.each { |table| @database.execute("DELETE FROM #{table}") }
    @database.execute_batch(REMOVE_PRIVATE_CONTENT)
    @database.execute_batch(UPDATE_COUNTERS)
    people = replace_people
    rebuild_search_indexes
    # Rails refuses to reset a database that is marked as production.
    @database.execute("UPDATE ar_internal_metadata SET value = 'development' WHERE key = 'environment'")
    people
  end

  private

  def check_tables
    unknown = tables - KEPT_TABLES - EMPTIED_TABLES
    unknown.reject! { |name| name.start_with?("sqlite_") || search_indexes.any? { |index| name.start_with?(index) } }
    return if unknown.empty?

    raise "Does #{unknown.to_sentence} hold personal data? Add it to KEPT_TABLES or EMPTIED_TABLES in #{self.class}"
  end

  def tables
    @tables ||= @database.execute("SELECT name FROM sqlite_master WHERE type = 'table'").flatten
  end

  def search_indexes
    tables.grep(/_search_index\z/)
  end

  def replace_people
    # Out of the way of the unique indexes on the new values.
    @database.execute("UPDATE users SET email = 'old-' || id, slug = 'old-' || id")
    reset_user_columns

    ids_with_role.each.with_index(1).to_h do |(id, admin), number|
      name = [ "Test", admin == 1 ? "Admin" : "User", (number if number > 1) ].compact.join(" ")
      # Nothing can be delivered to example.test.
      email = "#{SecureRandom.hex(4)}@example.test"
      @database.execute("UPDATE users SET email = ?, name = ?, title = ?, slug = ?, encrypted_password = ? WHERE id = ?",
        [ email, name, "Tester", name.parameterize, @encrypted_password, id ])
      [ name, email ]
    end
  end

  def reset_user_columns
    replaced = %w[email name title slug encrypted_password]
    defaults = @database.table_info("users").reject { |column| (KEPT_USER_COLUMNS + replaced).include?(column["name"]) }
    @database.execute("UPDATE users SET #{defaults.map { |column| "#{column['name']} = #{column['dflt_value'] || 'NULL'}" }.join(', ')}")
  end

  def ids_with_role
    @database.execute(<<~SQL)
      SELECT id, id IN (SELECT user_id FROM user_roles JOIN roles ON roles.id = role_id WHERE lower(roles.name) = 'admin') AS admin
      FROM users ORDER BY admin DESC, id
    SQL
  end

  # Rebuilt from the rows that are left, because an index keeps the words of deleted rows for a while.
  def rebuild_search_indexes
    search_indexes.each do |index|
      @database.execute("DELETE FROM #{index} WHERE rowid NOT IN (SELECT id FROM #{index.delete_suffix('_search_index').tableize})")
      @database.execute("INSERT INTO #{index}(#{index}) VALUES ('rebuild')")
    end
  end
end
