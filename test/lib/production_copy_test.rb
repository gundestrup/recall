# frozen_string_literal: true

require "test_helper"
require "tmpdir"

class ProductionCopyTest < ActiveSupport::TestCase
  # VACUUM cannot run inside the transaction that a test normally rolls back, so the rows are removed again below.
  self.use_transactional_tests = false

  setup do
    @directory = Pathname(Dir.mktmpdir)
    @path = @directory / "copy.sqlite3"
    @person = User.create!(name: "Zebediah Example", title: "Doctor", email: "zebediah@example.com",
      password: "a-local-password", confirmed_at: Time.current)
    @person.update_columns(current_sign_in_ip: "203.0.113.9", reset_password_token: "secret-token", failed_attempts: 3,
      locked_at: Time.current, last_sign_in_at: 2.years.ago)
  end

  teardown do
    @person.destroy!
    FileUtils.remove_entry(@directory)
  end

  test "all users and all content are in the copy" do
    counts = ProductionCopy.call(to: @path)

    assert_equal({ "users" => User.count, "categories" => Category.count, "piles" => Pile.count, "cards" => Card.count,
                   "active_storage_blobs" => ActiveStorage::Blob.count }, counts)
    { "users" => User, "piles" => Pile, "cards" => Card, "action_text_rich_texts" => ActionText::RichText }.each do |table, model|
      assert_equal model.ids.sort, rows("SELECT id FROM #{table} ORDER BY id").pluck("id"), table
    end
    copied = rows("SELECT * FROM users WHERE id = #{@person.id}").first
    assert_equal [ "Zebediah Example", "zebediah@example.com" ], copied.values_at("name", "email")
    assert copied["confirmed_at"], "an account that is not confirmed cannot get a new password"
    assert copied["last_sign_in_at"]
    assert_equal rows("SELECT COUNT(*) AS n FROM cards"), rows("SELECT COUNT(*) AS n FROM card_search_index")
    assert_equal "ok", rows("PRAGMA integrity_check").first["integrity_check"]
  end

  test "passwords, tokens, addresses and sign-ins stay on this machine" do
    ProductionCopy.call(to: @path)

    assert_equal [ "" ], rows("SELECT DISTINCT encrypted_password FROM users").pluck("encrypted_password")
    content = File.binread(@path)
    [ @person.encrypted_password, "secret-token", "203.0.113.9" ].each { |text| assert_not_includes content, text }
    copied = rows("SELECT * FROM users WHERE id = #{@person.id}").first
    assert_equal [ 0, nil ], copied.values_at("failed_attempts", "locked_at")
    ProductionCopy::EMPTIED_TABLES.each { |table| assert_empty rows("SELECT * FROM #{table}"), table }
  end

  test "a new column with a secret cannot be forgotten" do
    secret = User.column_names.grep(/password|token|remember|_ip\z/)

    assert_empty secret - ProductionCopy::CLEARED_USER_COLUMNS.keys
  end

  test "the copy is marked as production, readable by the owner only, and never replaces a file" do
    ProductionCopy.call(to: @path)

    assert_equal "production", rows("SELECT value FROM ar_internal_metadata WHERE key = 'environment'").first["value"]
    assert_equal 0o600, @path.stat.mode & 0o777
    assert_raises(ArgumentError) { ProductionCopy.call(to: @path) }
    assert_equal [ @path ], @directory.children
  end

  private

  def rows(sql)
    database = SQLite3::Database.new(@path.to_s, readonly: true, results_as_hash: true)
    database.execute(sql)
  ensure
    database&.close
  end
end
