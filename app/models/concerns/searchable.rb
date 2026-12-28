# frozen_string_literal: true

# Full-text search on SQLite FTS5 (activerecord-searchable). A model lists its fields in a `searchable` block, and
# the index follows its records through callbacks. Searches need every word, and each word matches the start of a
# word in the text (so "kardio" finds "kardiologi").
module Searchable
  extend ActiveSupport::Concern

  # An FTS5 query that is already safe: the gem must not sanitize it again.
  class Query < String
    # words: the search text. columns: restrict the match to these indexed fields.
    def self.build(text, columns = nil)
      words = text.to_s.scan(/[[:word:]]+/)
      return if words.empty?

      terms = words.map { |word| %("#{word}"*) }.join(" ")
      new(columns.present? ? "{#{Array(columns).join(' ')}} : (#{terms})" : terms)
    end
  end

  # Lets Query through and keeps every letter of ordinary text (the gem keeps only A-Z, which breaks æ, ø and å).
  module QuerySanitizer
    def sanitize_query(terms)
      return terms if terms.is_a?(Searchable::Query)

      Searchable::Query.build(terms)
    end
  end

  included do
    include ActiveRecord::Searchable
  end

  class_methods do
    # Matches in the indexed fields. columns narrows it to some of them.
    def search_text(pattern, columns = nil)
      query = Query.build(pattern, columns)
      query ? search(query) : none
    end

    def search_by_name(pattern)
      search_text(pattern, [ :name ])
    end

    def search_by_content(pattern)
      search_text(pattern)
    end
  end
end
