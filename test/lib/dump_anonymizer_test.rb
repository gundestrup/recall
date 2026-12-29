# frozen_string_literal: true

require "test_helper"
require "tmpdir"

class DumpAnonymizerTest < ActiveSupport::TestCase
  # VACUUM cannot run inside the transaction that a test normally rolls back, so the rows are removed again below.
  self.use_transactional_tests = false

  setup do
    @directory = Pathname(Dir.mktmpdir)
    @path = @directory / "copy.sqlite3"
    @records = []
  end

  teardown do
    @records.reverse_each(&:destroy!)
    FileUtils.remove_entry(@directory)
  end

  test "the people are replaced and can sign in with the given password" do
    add_private_person

    people = DumpAnonymizer.call(to: @path, password: "a-test-password")

    users = rows("SELECT * FROM users ORDER BY id")
    assert_equal User.count, users.size
    assert_equal people, users.to_h { |user| user.values_at("name", "email") }
    assert_equal "Test Admin", people.keys.first
    assert_equal "Test Admin", users.find { |user| user["id"] == users(:one).id }["name"]
    users.each do |user|
      assert_match(/\A\h{8}@example\.test\z/, user["email"])
      assert_equal user["name"].parameterize, user["slug"]
      assert BCrypt::Password.new(user["encrypted_password"]).is_password?("a-test-password#{Devise.pepper}")
    end
  end

  test "nothing personal is left anywhere in the file" do
    add_private_person

    DumpAnonymizer.call(to: @path, password: "a-test-password")

    content = File.binread(@path)
    [ "Zebediah", "zebediah", "Secretitle", "203.0.113.9", "secret-token", "secret-uid" ].each do |text|
      assert_not_includes content, text
    end
    DumpAnonymizer::EMPTIED_TABLES.each { |table| assert_empty rows("SELECT * FROM #{table}"), table }
  end

  test "content that visitors cannot see is removed, also from the search index" do
    pile = add(Pile.new(name: "Hiddenpile", category: categories(:one), user: users(:one), published: false))
    add(Card.new(head: "Hiddenparent", front: "Hiddenfront", back: "x", pile: pile, published: true))
    add(Card.new(head: "Hiddencard", front: "x", back: "Hiddenback", pile: public_pile, published: false))
    shown = add(Card.new(head: "Showncard", front: "Shownfront", back: "x", pile: public_pile, published: true))

    DumpAnonymizer.call(to: @path, password: "a-test-password")

    assert_no_match(/hidden/i, File.binread(@path))
    assert_equal [ shown.id ], rows("SELECT rowid FROM card_search_index WHERE card_search_index MATCH 'shownfront'").pluck("rowid")
    assert_equal Card.accessible_by(Ability.new(nil)).ids.sort, rows("SELECT id FROM cards ORDER BY id").pluck("id")
    assert_empty rows("PRAGMA foreign_key_check")
    assert_equal "ok", rows("PRAGMA integrity_check").first["integrity_check"]
    rows("SELECT id, cards_count FROM piles").each do |row|
      assert_equal rows("SELECT id FROM cards WHERE pile_id = #{row['id']}").size, row["cards_count"]
    end
  end

  test "the file is private, and an existing one is not replaced" do
    DumpAnonymizer.call(to: @path, password: "a-test-password")
    assert_equal 0o600, @path.stat.mode & 0o777

    assert_raises(ArgumentError) { DumpAnonymizer.call(to: @path, password: "a-test-password") }
  end

  test "an error leaves no copy with real data behind" do
    failing = Class.new(DumpAnonymizer) { def anonymize = raise("stop") }

    assert_raises(RuntimeError) { failing.call(to: @path, password: "a-test-password") }
    assert_empty @directory.children
  end

  test "a table nobody has decided about stops the copy" do
    connection = ApplicationRecord.connection
    connection.execute("CREATE TABLE newsletter_addresses (email TEXT)")

    error = assert_raises(RuntimeError) { DumpAnonymizer.call(to: @path, password: "a-test-password") }
    assert_includes error.message, "newsletter_addresses"
    assert_empty @directory.children
  ensure
    connection.execute("DROP TABLE newsletter_addresses")
  end

  private

  def add(record)
    record.save!
    @records << record
    record
  end

  def add_private_person
    person = add(User.new(name: "Zebediah Example", title: "Secretitle", email: "zebediah@example.com",
      password: "a-real-password", confirmed_at: Time.current))
    person.update_columns(current_sign_in_ip: "203.0.113.9", reset_password_token: "secret-token", uid: "secret-uid")
  end

  def public_pile
    Pile.accessible_by(Ability.new(nil)).first!
  end

  def rows(sql)
    database = SQLite3::Database.new(@path.to_s, readonly: true, results_as_hash: true)
    database.execute(sql)
  ensure
    database&.close
  end
end
