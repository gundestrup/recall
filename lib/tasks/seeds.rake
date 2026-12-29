# frozen_string_literal: true

namespace :db do
  desc "Bring the data over from the old site (IMPORT_FILE in .env.local, DRY_RUN=1 changes nothing)"
  task import_old_site: :environment do
    dry_run = ENV["DRY_RUN"] == "1"
    file = ENV["FILE"].presence || ENV["IMPORT_FILE"].presence || "storage/original.sqlite"
    results = OldSiteImport.call(File.expand_path(file), dry_run: dry_run)

    results.each { |name, result| puts "#{result.total.to_s.rjust(6)} #{name}: #{result.added} added, #{result.changed} changed" }
    puts dry_run ? "Dry run: nothing was saved." : "Done. Delete the file when you no longer need it: it holds email addresses and old passwords."
  end

  desc "Copy the database without personal data to storage/dumps (TO=path, PASSWORD=for every user)"
  task dump_anonymized: :environment do
    path = ENV["TO"].presence || "storage/dumps/recall-anonymized-#{Time.current.strftime('%Y%m%d-%H%M%S')}.sqlite3"
    password = ENV["PASSWORD"].presence || SecureRandom.base58(16)
    people = DumpAnonymizer.call(to: path, password: password)

    puts "Wrote #{path} with #{people.size} made-up users. Read the texts of the cards before you share it."
    people.first(3).each { |name, email| puts "  #{name}: #{email}" }
    puts "Password for all users: #{password}" if ENV["PASSWORD"].blank?
  end

  desc "Copy the database for the first start of the live site: all data, but no passwords (TO=path)"
  task dump_for_production: :environment do
    path = ENV["TO"].presence || "storage/dumps/production.sqlite3"
    counts = ProductionCopy.call(to: path)

    puts "Wrote #{path}: #{counts.slice(*ProductionCopy::COUNTED_TABLES).map { |table, count| "#{count} #{table}" }.join(', ')}."
    puts "It holds real names and email addresses. Delete it when it is on the server."
    puts "There are #{counts["active_storage_blobs"]} uploaded pictures in storage/. Copy them too." if counts["active_storage_blobs"].positive?
  end

  desc "Turn off two-step sign-in for a user who has lost the app and the backup codes (EMAIL=address)"
  task disable_two_factor: :environment do
    user = User.find_by(email: ENV["EMAIL"].to_s.strip.downcase) || abort("Nobody has that address. Use EMAIL=address.")
    user.disable_two_factor!
    puts "Two-step sign-in is off."
  end

  desc "Set a user's password, asked for on the terminal (EMAIL=address)"
  task set_password: :environment do
    require "io/console"
    user = User.find_by(email: ENV["EMAIL"].to_s.strip.downcase) || abort("Nobody has that address. Use EMAIL=address.")
    user.update(password: $stdin.getpass("New password for #{user.email}: ")) || abort(user.errors.full_messages.to_sentence)
    puts "Password changed."
  end
end
