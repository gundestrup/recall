require "test_helper"

# How the text of a search becomes an FTS5 query.
class SearchableFieldsTest < ActiveSupport::TestCase
  test "sanitize_query lets a ready-made query through and builds one from plain text" do
    sanitizer = Object.new.extend(Searchable::QuerySanitizer)
    ready = Searchable::Query.build("hjerte")

    assert_same ready, sanitizer.sanitize_query(ready)
    assert_equal '"hjerte"* "ører"*', sanitizer.sanitize_query("hjerte ører")
  end
end
