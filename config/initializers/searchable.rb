# frozen_string_literal: true

Rails.application.config.to_prepare do
  ActiveRecord::Searchable::QueryBuilder.prepend(Searchable::QuerySanitizer)
end
