# frozen_string_literal: true

namespace :version do
  desc "Show the version of the app"
  task show: :environment do
    puts AppVersion.new
  end

  desc "Raise the version, date the changelog and refresh the docs: bin/rails 'version:bump[patch]' (or minor, major)"
  task :bump, [ :part ] => :environment do |_task, args|
    puts "VERSION and CHANGELOG.md are now at #{AppVersion.new.bump(args[:part])}"
    ReadmeTemplateRenderer.new.update_all_readmes
  rescue ArgumentError => error
    abort error.message
  end
end
