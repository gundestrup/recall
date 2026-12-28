# frozen_string_literal: true

namespace :backfill_counter_culture do
  desc "Backfill counter culture counters with current data using counter_culture_fix_counts"

  task backfill_all: :environment do
    puts "Backfilling all counter culture counters..."

    puts "Backfilling piles..."
    Pile.counter_culture_fix_counts verbose: true
    puts "Piles counters updated"

    puts "Backfilling cards..."
    Card.counter_culture_fix_counts verbose: true
    puts "Cards counters updated"

    puts "Counter culture backfill completed!"
  end

  task backfill_piles: :environment do
    puts "Backfilling piles..."
    Pile.counter_culture_fix_counts verbose: true
    puts "Piles backfill completed!"
  end

  task backfill_cards: :environment do
    puts "Backfilling cards..."
    Card.counter_culture_fix_counts verbose: true
    puts "Cards backfill completed!"
  end
end
