# frozen_string_literal: true

# Fills an empty development database with the made-up sample. Data that is there already is never replaced, and the
# live site starts with the data from the old site (docs/database.md).
if Rails.env.production?
  puts "Production has no seeds."
elsif User.exists?
  puts "The database already has data: seeds skipped. bin/rails db:reset deletes it and starts over with the sample."
else
  require_relative "seeds/sample_seeder"
  SampleSeeder.run
  puts "Loaded the made-up sample: #{Pile.count} piles with #{Card.count} cards."
end
