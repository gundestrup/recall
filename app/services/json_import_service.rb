# frozen_string_literal: true

# Service for importing cards from JSON files into piles with rich text support
class JsonImportService
  class << self
    include CardImport

    def import_cards(json_content, pile, _user)
      cards_data = parse_cards(json_content)
      return error_result("No cards found in JSON") if cards_data.empty?

      import_list(cards_data, pile)
    rescue JSON::ParserError => e
      error_result("Invalid JSON format: #{e.message}")
    rescue StandardError => e
      Rails.logger.error("[JsonImportService] unexpected #{e.class} during import")
      error_result("Processing failed: #{e.message}")
    end

    private

    def parse_cards(json_content)
      data = JSON.parse(json_content.to_s.dup.force_encoding(Encoding::UTF_8).delete_prefix("\uFEFF"))
      data['cards'] || []
    end

    # An invalid card is skipped, but an unexpected failure undoes the whole import.
    # A file with a single card has nothing to undo, so it is reported as skipped.
    def import_list(cards_data, pile)
      result = empty_result

      ActiveRecord::Base.transaction do
        cards_data.each.with_index(1) do |card_data, number|
          card_result = process_card_data(card_data, pile, number)
          tally(result, card_result, "Card #{number}")
          next unless card_result[:exception] && cards_data.length > 1

          discard_tally(result)
          raise ActiveRecord::Rollback
        end
      end

      finish(result)
    end

    def process_card_data(card_data, pile, number)
      save_card(pile, card_data['head']&.strip, card_data['front']&.strip) do
        { back: card_data['back']&.strip, note: card_data['note']&.strip }
      end
    rescue StandardError => e
      Rails.logger.error("[JsonImportService] unexpected #{e.class} while processing card #{number}")
      error_result("Card processing failed: #{e.message}").merge(exception: e.message)
    end
  end
end
