# frozen_string_literal: true

# Service for exporting piles and their cards to CSV format
class CsvExportService
  require 'csv'

  # A spreadsheet would run a text that starts like this as a formula, so it gets an apostrophe in front. Texts that
  # already have one get another, so that CsvImportService can always take exactly one away.
  FORMULA = /\A'*[=+\-@\t\r]/

  class << self
    def export_pile(pile, cards = nil)
      # Use provided cards or default to all pile cards
      cards_to_export = cards || pile.cards

      CSV.generate(headers: true) do |csv|
        # Add header row - simple format
        csv << [ 'head', 'front', 'back', 'note' ]

        # Export each card with proper quoting
        cards_to_export.by_position.each do |card|
          csv << [
            sanitize_csv_field(card.head),
            sanitize_csv_field(rich_text_to_plain(card.front)),
            sanitize_csv_field(rich_text_to_plain(card.back)),
            sanitize_csv_field(card.note),
          ]
        end
      end
    end

    private

    def rich_text_to_plain(rich_text)
      return '' if rich_text.nil?

      # Convert ActionText rich text to plain text
      rich_text.to_plain_text
    end

    def sanitize_csv_field(value)
      value = value.to_s
      value.match?(FORMULA) ? "'#{value}" : value
    end
  end
end
