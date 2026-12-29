# frozen_string_literal: true

# SQLite only ignores case for A-Z. unicode_lower does it for every letter, so searches and
# `uniqueness: { case_sensitive: false }` validations also match æ/Æ, ø/Ø and å/Å.
module SqliteUnicode
  def self.lower(node)
    Arel::Nodes::NamedFunction.new("unicode_lower", [ node ])
  end

  def configure_connection
    super
    @raw_connection.create_function("unicode_lower", 1) do |function, value|
      function.result = value && value.to_s.dup.force_encoding(Encoding::UTF_8).downcase
    end
  end

  # Used by validates uniqueness: { case_sensitive: false }.
  def case_insensitive_comparison(attribute, value)
    SqliteUnicode.lower(attribute).eq(SqliteUnicode.lower(Arel::Nodes.build_quoted(value, attribute)))
  end
end

ActiveSupport.on_load(:active_record_sqlite3adapter) { prepend SqliteUnicode }
