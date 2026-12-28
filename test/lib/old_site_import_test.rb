# frozen_string_literal: true

require "test_helper"
require "rake"
require "tmpdir"

class OldSiteImportTest < ActiveSupport::TestCase
  # The structure that DBeaver makes from the old MySQL tables.
  TABLES = {
    "users" => "id int, login varchar(255), email varchar(255), title varchar(255), name varchar(255), pile_last int,
      last_visit TIMESTAMP, admin tinyint, crypted_password varchar(40), salt varchar(40), created_at TIMESTAMP,
      updated_at TIMESTAMP, activation_code varchar(40), activated_at TIMESTAMP, password_reset_code varchar(40)",
    "categories" => "id int, name varchar(255), categories_types_id int",
    "piles" => "id int, name varchar(255), user_id int, category_id int, created_at TIMESTAMP, updated_at TIMESTAMP, popularity int",
    "cards" => 'id int, head varchar(255), front TEXT, back TEXT, note TEXT, user_id int, pile_id int, created_at TIMESTAMP,
      updated_at TIMESTAMP, "position" int',
  }.freeze

  setup do
    @directory = Pathname(Dir.mktmpdir)
    @file = @directory / "old.sqlite"
    CategoryType.update_all(published: true)
    build_old_database
  end

  teardown { FileUtils.remove_entry(@directory) }

  test "everything comes over with its id, counts, addresses and search" do
    results = OldSiteImport.call(@file)

    assert_equal({ "users" => 2, "categories" => 1, "piles" => 2, "cards" => 4 }, results.transform_values(&:added))
    pile = Pile.find(1)
    assert_equal [ "Hjertet", 1, 1, 5000, true ], [ pile.name, pile.user_id, pile.category_id, pile.popularity, pile.public? ]
    assert_equal [ 3, "hjertet" ], [ pile.cards_count, pile.slug ]
    assert_equal [ 2, 4 ], Category.find(1).then { |category| [ category.piles_count, category.cards_count ] }
    assert_equal [ 1, 3 ], User.find(1).then { |user| [ user.piles_count, user.cards_count ] }
    assert_includes Card.search_by_content("Ventriklerne"), Card.find(1)
    assert_equal Time.utc(2007, 8, 11, 19, 51, 51), Card.find(1).created_at
    assert_equal Time.utc(2010, 1, 17, 10, 41, 48), Card.find(1).updated_at
  end

  test "names are plain text and the texts of a card keep their formatting" do
    OldSiteImport.call(@file)

    card = Card.find(1)
    assert_equal "Højre & venstre side", card.head
    assert_equal "Hvad pumper?", card.front.to_plain_text
    assert_includes card.back.to_s, "<strong>Ventriklerne</strong>"
    assert_equal "Se <nr. 3", card.note
  end

  test "a name that is used twice gets the id added, and cards keep their old order" do
    OldSiteImport.call(@file)

    assert_equal [ [ 1, "Klapper (3)" ], [ 2, "Højre & venstre side" ], [ 3, "klapper" ] ], Pile.find(1).cards.pluck(:position, :head)
    assert_equal [ "Hjertet", "HJERTET (2)" ], Pile.where(id: [ 1, 2 ]).order(:id).pluck(:name)
  end

  test "all accounts can choose a password, and the old one never comes over" do
    OldSiteImport.call(@file)

    admin, member = User.find([ 1, 2 ])
    assert admin.has_role?(:admin)
    assert_not member.admin?
    assert_equal [ "anna@example.com", "-" ], [ admin.email, admin.title ]
    [ admin, member ].each do |user|
      assert_equal "", user.encrypted_password
      assert user.confirmed?
      assert user.valid?, user.errors.full_messages.to_sentence
    end
    assert_equal Time.utc(2016, 9, 19, 17, 30), admin.last_sign_in_at
    assert_nil member.last_sign_in_at
  end

  test "an account that was never activated only comes over when it owns a pile" do
    old "INSERT INTO users (id, email, name, created_at) VALUES (90, 'never@example.com', 'Never', '2010-01-01 10:00:00')"

    assert_equal 2, OldSiteImport.call(@file).fetch("users").total
    assert_not User.exists?(90)

    old "UPDATE users SET activated_at = NULL WHERE id = 2"
    old "UPDATE piles SET user_id = 2 WHERE id = 2"
    User.find(2).destroy!
    OldSiteImport.call(@file)
    assert User.find(2).confirmed?
  end

  test "a newer file updates read counts and newer versions, and leaves what was changed here" do
    OldSiteImport.call(@file)
    edited_here = Card.find(2)
    edited_here.update!(head: "Changed here", back: "Changed here")
    Pile.find(2).update!(name: "Renamed here")
    User.find(2).update!(password: "a-new-password-here")
    old "UPDATE piles SET popularity = 5400 WHERE id = 1"
    old "UPDATE cards SET head = 'Ny overskrift', back = 'Nyt svar', updated_at = '2026-12-01 10:00:00.0' WHERE id = 1"
    old "UPDATE cards SET head = 'Not newer' WHERE id = 3"
    old "INSERT INTO cards VALUES (9, 'Nyt kort', 'a', 'b', NULL, 1, 1, '2026-12-02 10:00:00.0', '2026-12-02 10:00:00.0', NULL)"

    results = OldSiteImport.call(@file)

    assert_equal [ [ 0, 0 ], [ 0, 0 ], [ 0, 1 ], [ 1, 1 ] ], results.values.map { |result| [ result.added, result.changed ] }
    assert_equal [ 5400, 4 ], Pile.find(1).then { |pile| [ pile.popularity, pile.cards_count ] }
    assert_equal [ "Ny overskrift", "Nyt svar" ], Card.find(1).then { |card| [ card.head, card.back.to_plain_text ] }
    assert_equal [ "Changed here", "Changed here" ], edited_here.reload.then { |card| [ card.head, card.back.to_plain_text ] }
    assert_equal "Klapper (3)", Card.find(3).head
    assert_equal 4, Card.find(9).position
    assert_equal "Renamed here", Pile.find(2).name
    assert User.find(2).valid_password?("a-new-password-here")
    assert_includes Card.search_by_content("overskrift"), Card.find(1)
  end

  test "a dry run and an error change nothing" do
    before = counts

    assert_equal 4, OldSiteImport.call(@file, dry_run: true)["cards"].added
    assert_equal before, counts

    old "UPDATE cards SET pile_id = 77 WHERE id = 4"
    assert_raises(ActiveRecord::InvalidForeignKey) { OldSiteImport.call(@file) }
    assert_equal before, counts
  end

  test "a record that was made here is never mixed with one from the old site" do
    mine = Card.new(id: 4, head: "Mine", pile: piles(:one)).tap(&:save!)

    error = assert_raises(RuntimeError) { OldSiteImport.call(@file) }
    assert_match(/Card 4 was made here/, error.message)
    assert_equal "Mine", mine.reload.head
    assert_not Pile.exists?(1)
  end

  test "a file that the tables were copied to twice is refused" do
    old "INSERT INTO cards SELECT * FROM cards"

    assert_match(/cards was copied .* more than once/, assert_raises(ArgumentError) { OldSiteImport.call(@file) }.message)
  end

  test "an incomplete file is refused" do
    old "DELETE FROM piles"
    assert_match(/piles is empty/, assert_raises(ArgumentError) { OldSiteImport.call(@file) }.message)
    old "DROP TABLE cards"
    old "INSERT INTO piles (id) VALUES (1)"
    assert_match(/not a complete copy.*cards/, assert_raises(ArgumentError) { OldSiteImport.call(@file) }.message)
    assert_match(/does not exist/, assert_raises(ArgumentError) { OldSiteImport.call(@directory / "none.sqlite") }.message)
  end

  test "it never runs on the live site" do
    before = counts
    original = Rails.env
    Rails.env = "production"
    assert_match(/live site/, assert_raises(RuntimeError) { OldSiteImport.call(@file) }.message)
    assert_equal before, counts
  ensure
    Rails.env = original
  end

  test "the command reports what it did" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("db:import_old_site")
    settings = ENV.to_h.slice("FILE", "IMPORT_FILE")
    ENV["DRY_RUN"] = "1"
    # FILE wins over the setting in .env.local.
    [ { "IMPORT_FILE" => @file.to_s }, { "IMPORT_FILE" => "none.sqlite", "FILE" => @file.to_s } ].each do |names|
      ENV.update(names)
      output, = capture_io { Rake::Task["db:import_old_site"].execute }

      assert_match(/4 cards: 4 added, 0 changed/, output)
      assert_match(/nothing was saved/, output)
      assert_not Card.exists?(1)
    end
  ensure
    %w[FILE IMPORT_FILE].each { |name| ENV[name] = settings[name] }
    ENV.delete("DRY_RUN")
  end

  private

  def counts
    [ User, UserRole, CategoryType, Category, Pile, Card, ActionText::RichText ].map(&:count)
  end

  def old(sql)
    database = SQLite3::Database.new(@file.to_s)
    database.execute(sql)
  ensure
    database&.close
  end

  def build_old_database
    TABLES.each { |name, columns| old "CREATE TABLE #{name} (#{columns})" }
    old "INSERT INTO users VALUES
      (1, 'anna', 'Anna@Example.com ', '', 'Anna', 1, '2016-09-19 17:30:00.0', 1, 'old-digest', 'salt', NULL, '2016-09-19 17:30:00.0', NULL, '2007-08-19 17:56:34.0', NULL),
      (2, 'bo', 'bo@example.com', 'stud.med', 'Bo', 1, NULL, 0, 'old-digest', 'salt', '2011-01-01 08:00:00.0', NULL, 'code', NULL, NULL)"
    old "INSERT INTO categories VALUES (1, 'Anatomi', 0)"
    old "INSERT INTO piles VALUES
      (1, 'Hjertet', 1, 1, '2007-08-10 19:52:03.0', '2026-12-28 06:17:41.0', 5000),
      (2, 'HJERTET', 2, 1, '2011-02-01 19:52:03.0', '2026-12-28 06:13:08.0', 12)"
    old "INSERT INTO cards VALUES
      (1, 'H&oslash;jre &amp;<br>venstre side ', 'Hvad pumper?', '<p><strong>Ventriklerne</strong></p>', 'Se &lt;nr. 3', 1, 1, '2007-08-11 19:51:51.0', '2010-01-17 10:41:48.0', 1),
      (2, 'klapper', 'Front', 'Back', NULL, 1, 1, '2007-08-11 19:51:52.0', '2010-01-17 10:41:48.0', 2),
      (3, 'Klapper', 'Front', 'Back', '', 1, 1, '2007-08-11 19:51:53.0', '2010-01-17 10:41:48.0', NULL),
      (4, 'Klapper', 'Front', NULL, NULL, 2, 2, '2011-02-01 19:51:53.0', '2011-02-01 19:51:53.0', NULL)"
  end
end
