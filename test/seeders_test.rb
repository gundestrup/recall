# frozen_string_literal: true

require "test_helper"
require "tmpdir"

require Rails.root.join("db", "seeds", "sample_seeder")

class SeedersTest < ActiveSupport::TestCase
  test "the sample loads completely" do
    SampleSeeder.run

    %w[users roles user_roles category_types categories piles cards action_text_rich_texts].each do |table|
      rows = YAML.safe_load_file(SampleSeeder::DIRECTORY.join("#{table}.yml"), permitted_classes: [ Time ])
      count = ActiveRecord::Base.connection.select_value("SELECT COUNT(*) FROM #{table}")
      assert_equal rows.size, count, "every row of #{table} should load"
    end
    assert User.find_by!(email: "admin@irecall.dk").has_role?(:admin)
    assert_equal "Copenhagen", Card.find_by!(head: "Capital of Denmark").back.to_plain_text
    assert_includes Card.search_by_content("Copenhagen"), Card.find_by!(head: "Capital of Denmark")
    assert_empty ActiveRecord::Base.connection.select_all("PRAGMA foreign_key_check").to_a
  end

  test "an error in one file leaves the database as it was" do
    counts = -> { [ User, Category, Pile, Card, ActionText::RichText ].map(&:count) }
    before = counts.call

    Dir.mktmpdir do |directory|
      FileUtils.cp(SampleSeeder::DIRECTORY.glob("*.yml"), directory)
      cards = YAML.safe_load_file(File.join(directory, "cards.yml"), permitted_classes: [ Time ])
      cards.last["head"] = nil
      File.write(File.join(directory, "cards.yml"), cards.to_yaml)

      assert_raises(ActiveRecord::NotNullViolation) { SampleSeeder.run(directory) }
    end

    assert_equal before, counts.call
    assert_includes Card.search_by_content(cards(:one).head), cards(:one)
  end

  test "the sample counters match its rows" do
    SampleSeeder.run

    Pile.find_each { |pile| assert_equal pile.cards.count, pile.cards_count, pile.name }
    Category.find_each { |category| assert_equal category.piles.count, category.piles_count, category.name }
    User.find_each { |user| assert_equal user.piles.count, user.piles_count, user.name }
  end

  test "the admin of the sample can get a password" do
    ENV["SEED_ADMIN_PASSWORD"] = "a-password-for-the-admin"
    SampleSeeder.run

    assert User.find_by!(email: "admin@irecall.dk").valid_password?("a-password-for-the-admin")
  ensure
    ENV.delete("SEED_ADMIN_PASSWORD")
  end

  test "seeding never replaces data and never fills the live site" do
    emails = User.pluck(:email)
    assert_match(/already has data/, capture_io { load Rails.root.join("db", "seeds.rb") }.first)
    assert_equal emails, User.pluck(:email)

    User.where.missing(:piles).delete_all
    with_production_env { assert_match(/no seeds/, capture_io { load Rails.root.join("db", "seeds.rb") }.first) }
    assert_not User.exists?(email: "student1@example.com")
  end

  test "the private data folders are ignored by git and left out of Docker images" do
    %w[.gitignore .dockerignore].each do |file|
      lines = Rails.root.join(file).readlines(chomp: true)
      assert_includes lines, "/db/seeds/current/", file
      assert_includes lines, "/db/seeds/2009/", file
    end
  end

  test "database files and backups are ignored wherever they lie" do
    ignored = Rails.root.join(".gitignore").readlines(chomp: true)
    image = Rails.root.join(".dockerignore").readlines(chomp: true)

    assert_empty %w[*.sqlite* /backups/] - ignored
    assert_empty %w[**/*.sqlite* /backups/] - image
  end

  private

  def with_production_env
    original = Rails.env
    Rails.env = "production"
    yield
  ensure
    Rails.env = original
  end
end
