require "test_helper"

class SolidDatabasesConfigurationTest < ActiveSupport::TestCase
  CONFIG_PATH = Rails.root.join("config", "database.yml")

  test "every environment uses SQLite" do
    configurations.slice("development", "test", "production").each_value do |environment|
      environment.each_value do |database|
        assert_equal "sqlite3", database.fetch("adapter")
      end
    end
  end

  test "recorded errors have a database of their own, and development adds the queue database" do
    assert_equal %w[primary error_dashboard], configurations.fetch("test").keys
    assert_equal %w[primary queue error_dashboard], configurations.fetch("development").keys
  end

  test "production keeps the Solid Cache, Queue and Cable tables in files of their own" do
    production = configurations.fetch("production")

    assert_equal %w[primary cache queue cable error_dashboard], production.keys
    files = production.values.map { |database| database.fetch("database") }
    assert_equal files.size, files.uniq.size
    assert_equal "queue_schema.rb", production.fetch("queue").fetch("schema_dump")
    assert_equal "cache_schema.rb", production.fetch("cache").fetch("schema_dump")
    assert_equal "cable_schema.rb", production.fetch("cable").fetch("schema_dump")
    assert_equal "error_dashboard_schema.rb", production.fetch("error_dashboard").fetch("schema_dump")
  end

  test "the schema files for the Solid databases exist" do
    %w[cache queue cable error_dashboard].each do |name|
      assert Rails.root.join("db", "#{name}_schema.rb").exist?, "db/#{name}_schema.rb is missing"
    end
  end

  private

  def configurations
    @configurations ||= YAML.safe_load(ERB.new(CONFIG_PATH.read).result, aliases: true)
  end
end
