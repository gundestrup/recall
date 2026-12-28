# Concern for timestamp-related functionality
module Timestampable
  extend ActiveSupport::Concern

  # Scopes
  included do
    scope :recent, ->(limit = nil) {
      relation = order(created_at: :desc)
      limit ? relation.limit(limit) : relation
    }
    scope :recently_updated, ->(limit = nil) {
      relation = order(updated_at: :desc)
      limit ? relation.limit(limit) : relation
    }
  end
end
