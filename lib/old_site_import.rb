# frozen_string_literal: true

# Brings users, categories, piles and cards over from the old site (bin/rails db:import_old_site). The file is an
# SQLite copy of its MySQL database, made with DBeaver (docs/database.md). It is only read.
#
# Records keep their id, so the import can run again with a newer file. It adds what is missing, updates the read
# counts, and replaces a user or a card only when the old site's version is newer. What was changed here stays.
#
# Accounts that were never activated are left out, unless they own a pile.
#
# The old passwords are never read; everyone chooses a new one. The old site stores its times in UTC.
class OldSiteImport
  COLUMNS = {
    "users" => %w[id email name title admin activated_at last_visit created_at updated_at],
    "categories" => %w[id name],
    "piles" => %w[id name user_id category_id popularity created_at],
    "cards" => %w[id head front back note pile_id position created_at updated_at],
  }.freeze
  # The old site has no types.
  CATEGORY_TYPE = "Medicine"

  Result = Data.define(:total, :added, :changed)

  # @param dry_run [Boolean] do everything, then roll back
  # @return [Hash{String => Result}] what happened to each kind of record
  def self.call(file, dry_run: false)
    raise "The live site has newer data than the old one" if Rails.env.production?

    new(file).call(dry_run: dry_run)
  end

  def initialize(file)
    raise ArgumentError, "#{file} does not exist" unless File.file?(file)

    @old = read(file)
  end

  # All or nothing: an error leaves the database as it was.
  def call(dry_run:)
    results = nil
    ApplicationRecord.transaction(requires_new: true) do
      results = { "users" => users, "categories" => categories, "piles" => piles, "cards" => cards }
      finish
      raise ActiveRecord::Rollback if dry_run
    end
    results
  end

  private

  # The rows are written without callbacks. This is what the callbacks would have done.
  def finish
    [ User, CategoryType, Category, Pile, Card ].each do |model|
      # Validating makes the slug. Saving would also change updated_at.
      model.where(slug: nil).find_each { |record| record.update_columns(slug: record.tap(&:valid?).slug) }
    end
    [ Category, Pile, Card ].each(&:counter_culture_fix_counts)
    [ CategoryType, Category, Pile, Card.where(id: @written_cards).with_rich_text_front.with_rich_text_back ].each(&:reindex_all)
  end

  def read(file)
    database = SQLite3::Database.new(file.to_s, readonly: true, results_as_hash: true)
    COLUMNS.to_h do |table, columns|
      rows = database.execute("SELECT #{columns.join(', ')} FROM #{table} ORDER BY id")
      raise ArgumentError, "The table #{table} is empty in #{file}" if rows.empty?
      raise ArgumentError, "The table #{table} was copied to #{file} more than once" if rows.uniq { |row| row["id"] }.size < rows.size

      [ table, rows ]
    end
  rescue SQLite3::Exception => error
    raise ArgumentError, "#{file} is not a complete copy of the old database: #{error.message}"
  ensure
    database&.close
  end

  def users
    owners = @old["piles"].pluck("user_id").to_set
    selected = @old["users"].select { |row| row["activated_at"] || owners.include?(row["id"]) }
    rows = selected.map { |row| user_attributes(row) }
    added, changed = write_newer(User, rows, %i[email name title confirmed_at last_sign_in_at updated_at])
    make_admins(rows.select { |row| row[:admin] }.pluck(:id) & added)
    Result.new(rows.size, added.size, changed.size)
  end

  def user_attributes(row)
    confirmed_at = time(row["activated_at"])
    created_at = time(row["created_at"]) || confirmed_at
    # Owners of piles who never activated are confirmed too, or they could not choose a new password.
    { id: row["id"], email: row["email"].strip.downcase, name: plain(row["name"]), title: plain(row["title"]).presence || "-",
      admin: row["admin"] == 1, confirmed_at: confirmed_at || created_at, last_sign_in_at: time(row["last_visit"]),
      created_at: created_at, updated_at: time(row["updated_at"]) || created_at }
  end

  def make_admins(ids)
    return if ids.empty?

    role = Role.create_with(description: "Administrator").find_or_create_by!(name: "admin")
    UserRole.insert_all!(ids.map { |id| { user_id: id, role_id: role.id } })
  end

  def categories
    CategoryType.insert_all!([ { name: CATEGORY_TYPE, published: true } ]) if CategoryType.none?
    type_id = CategoryType.minimum(:id)
    rows = @old["categories"].map { |row| { id: row["id"], name: plain(row["name"]), category_type_id: type_id, published: true } }
    added = rows.pluck(:id) - Category.ids
    Category.insert_all(rows, unique_by: :id)
    Result.new(rows.size, added.size, 0)
  end

  # On the old site, reading a pile changes its updated_at, so it does not tell whether the pile was edited.
  def piles
    rows = unique_names(@old["piles"], "name", "category_id").map do |row, name|
      created_at = time(row["created_at"])
      { id: row["id"], name: name, user_id: row["user_id"], category_id: row["category_id"], popularity: row["popularity"],
        published: true, created_at: created_at, updated_at: created_at }
    end
    here = same_records(Pile, rows)
    reads = Pile.where(id: here.keys).pluck(:id, :popularity).to_h
    Pile.upsert_all(rows, unique_by: :id, update_only: :popularity, record_timestamps: false)
    Result.new(rows.size, rows.size - here.size, rows.count { |row| reads.fetch(row[:id], row[:popularity]) != row[:popularity] })
  end

  def cards
    positions = new_positions
    rows = unique_names(@old["cards"], "head", "pile_id").map do |row, head|
      { id: row["id"], head: head, note: plain_lines(row["note"]), pile_id: row["pile_id"], position: positions[row["id"]],
        published: true, created_at: time(row["created_at"]), updated_at: time(row["updated_at"]) }
    end
    added, changed = write_newer(Card, rows, %i[head note pile_id updated_at])
    @written_cards = added + changed
    write_texts(rows.select { |row| @written_cards.include?(row[:id]) })
    Result.new(rows.size, added.size, changed.size)
  end

  # New cards come after the ones that are here, in the old order. Many old cards have no position; those come first.
  # @return [Hash{Integer => Integer}] by card id
  def new_positions
    last = Card.group(:pile_id).maximum(:position)
    here = Card.ids.to_set
    @old["cards"].reject { |row| here.include?(row["id"]) }.sort_by { |row| [ row["position"].to_i, row["id"] ] }
      .to_h { |row| [ row["id"], last[row["pile_id"]] = last[row["pile_id"]].to_i + 1 ] }
  end

  # Action Text cleans the HTML itself when it is saved.
  def write_texts(cards)
    old = @old["cards"].index_by { |row| row["id"] }
    rows = cards.flat_map do |card|
      old[card[:id]].slice("front", "back").map do |name, html|
        { record_type: "Card", record_id: card[:id], name: name, body: html.to_s, **card.slice(:created_at, :updated_at) }
      end
    end
    return if rows.empty?

    ActionText::RichText.upsert_all(rows, unique_by: %i[record_type record_id name], update_only: %i[body updated_at],
      record_timestamps: false)
  end

  # @return [Array(Array<Integer>, Array<Integer>)] the ids of the added and of the replaced records
  def write_newer(model, rows, columns)
    here = same_records(model, rows)
    added, known = rows.partition { |row| !here.key?(row[:id]) }
    changed = known.select { |row| row[:updated_at] > here[row[:id]] }
    if (written = added + changed).any?
      model.upsert_all(written, unique_by: :id, update_only: columns, record_timestamps: false)
    end
    [ added.pluck(:id), changed.pluck(:id) ]
  end

  # A record made here can have the same id as a newer one from the old site. Those must never be mixed.
  # @return [Hash{Integer => Time}] when the records that are here already were changed
  def same_records(model, rows)
    here = model.where(id: rows.pluck(:id)).index_by(&:id)
    rows.each do |row|
      record = here[row[:id]]
      next if record.nil? || record.created_at == row[:created_at]

      raise "#{model.name} #{row[:id]} was made here and is not the one from the old site. Nothing was changed."
    end
    here.transform_values(&:updated_at)
  end

  # A name may be used once in each pile or category. The old site allowed more, so the later ones get their id added.
  # @return [Array<Array(Hash, String)>] each row with its name
  def unique_names(rows, column, scope)
    used = Set.new
    rows.map do |row|
      name = plain(row[column])
      name = "#{name} (#{row['id']})" unless used.add?([ row[scope], name.downcase ])
      [ row, name ]
    end
  end

  # The old site stored names as HTML, with "&oslash;" for "ø" and "<br>" in the middle of some.
  def plain(html)
    plain_lines(html).to_s.squish
  end

  def plain_lines(html)
    ActionText::Content.new(html).to_plain_text.strip if html
  end

  def time(value)
    Time.find_zone!("UTC").parse(value) if value
  end
end
