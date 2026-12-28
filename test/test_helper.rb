# frozen_string_literal: true

ENV["RAILS_ENV"] ||= "test"

if ENV["COVERAGE"].nil? || ENV["COVERAGE"] == "1"
  require "simplecov"

  SimpleCov.start("rails") do
    command_name "test-#{Process.pid}"
    merge_timeout 86_400
    enable_coverage :branch
    # CI sends coverage.xml to Codecov.
    if ENV["CI"]
      require "simplecov-cobertura"
      formatter SimpleCov::Formatter::MultiFormatter.new([ SimpleCov::Formatter::HTMLFormatter, SimpleCov::Formatter::CoberturaFormatter ])
    end
  end
end

require_relative "../config/environment"
require "rails/test_help"
require_relative "support/shared_test_helper"
require_relative "support/swap_method_helper"

# Fixtures are inserted with SQL, which skips the callbacks that keep the full-text indexes up to date. The indexes
# are rebuilt each time a test class loads its fixtures (before the test transaction starts, so the rows persist).
module RebuildSearchIndexesAfterFixtures
  def load_fixtures(config)
    loaded = super
    %w[CategoryType Category Pile Card].each do |name|
      model = name.constantize
      model.connection.execute("DELETE FROM #{model.search_configuration.search_table_name}")
      scope = model == Card ? model.includes(:rich_text_front, :rich_text_back) : model.all
      scope.find_each(&:reindex)
    end
    loaded
  end
end
ActiveRecord::TestFixtures.prepend(RebuildSearchIndexesAfterFixtures)

class ActiveSupport::TestCase
  include SwapMethodHelper

  # One database per worker (recall_test.sqlite3_0, recall_test.sqlite3_1, ...). Set PARALLEL_WORKERS=1 to run in order.
  parallelize(workers: ENV.fetch("PARALLEL_WORKERS", :number_of_processors).then { |n| n.is_a?(String) ? n.to_i : n })

  parallelize_setup do |worker|
    SimpleCov.command_name "test-worker-#{worker}" if defined?(SimpleCov)
  end

  parallelize_teardown do |_worker|
    SimpleCov.result if defined?(SimpleCov)
  end

  # A request can switch the locale; it must not leak into the next test running in the same worker.
  setup { I18n.locale = I18n.default_locale }
  teardown { I18n.locale = I18n.default_locale }

  fixtures :users, :roles, :user_roles, :categories, :category_types,
    :piles, :cards, :user_preferences, :user_learnings, :"action_text/rich_texts"
end
