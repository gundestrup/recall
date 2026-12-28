# frozen_string_literal: true

# Copies the database to a new file and lets the block change the copy. The original is only read, so this is safe
# while the app runs.
module DatabaseCopy
  # Yields the copy as an SQLite3::Database, in one transaction.
  # @return what the block returns
  def self.create(to)
    path = Pathname(to)
    raise ArgumentError, "#{path} exists; choose another name" if path.exist?

    path.dirname.mkpath
    # Real data until the block is done, so it gets the name that was asked for only at the end.
    unfinished = path.sub_ext(".unfinished-#{SecureRandom.hex(4)}.sqlite3")
    copy_database(unfinished)
    result = change(unfinished) { |database| yield database }
    unfinished.rename(path)
    result
  ensure
    Pathname.glob("#{unfinished}*").each(&:delete) if unfinished
  end

  # SQLite makes the copy itself, so it is consistent.
  def self.copy_database(path)
    File.open(path, File::CREAT | File::EXCL | File::WRONLY, 0o600) { }
    connection = ApplicationRecord.connection
    connection.execute("VACUUM INTO #{connection.quote(path.to_s)}")
  end
  private_class_method :copy_database

  def self.change(path)
    database = SQLite3::Database.new(path.to_s)
    result = database.transaction { yield database }
    # Removes what the changed and deleted rows leave behind in the file.
    database.execute("VACUUM")
    result
  ensure
    database&.close
  end
  private_class_method :change
end
