# frozen_string_literal: true

# Service for importing cards from JSON files into piles with rich text support
class JsonImportService
  class << self
    def import_cards(json_content, pile, user)
      result = {
        success: false,
        imported_count: 0,
        skipped_count: 0,
        renamed_count: 0,
        renamed_cards: [],
        errors: [],
      }

      begin
        data = JSON.parse(json_content.to_s.dup.force_encoding(Encoding::UTF_8).delete_prefix("\uFEFF"))
        cards_data = data['cards'] || []

        return error_result("No cards found in JSON") if cards_data.empty?

        # Process each card
        ActiveRecord::Base.transaction do
          cards_data.each_with_index do |card_data, index|
            card_result = process_card_data(card_data, pile, user, index + 1)

            if card_result[:success]
              result[:imported_count] += 1

              # Track renamed cards
              if card_result[:was_renamed]
                result[:renamed_count] += 1
                result[:renamed_cards] << {
                  original: card_result[:original_head],
                  new: card_result[:new_head],
                }
              end
            else
              result[:skipped_count] += 1
              result[:errors] << "Card #{index + 1}: #{card_result[:error]}"

              next unless cards_data.length > 1 && card_result[:error].start_with?("Card processing failed:")

              result[:imported_count] = 0
              result[:skipped_count] = 0
              result[:renamed_count] = 0
              result[:renamed_cards] = []
              raise ActiveRecord::Rollback
            end
          end
        end

        result[:success] = result[:imported_count] > 0
        result

      rescue JSON::ParserError => e
        error_result("Invalid JSON format: #{e.message}")
      rescue StandardError => e
        Rails.logger.error("[JsonImportService] unexpected #{e.class} during import")
        error_result("Processing failed: #{e.message}")
      end
    end

    private

    def process_card_data(card_data, pile, user, card_number)
      begin
        # Extract and validate required fields
        head = card_data['head']&.strip
        front_html = card_data['front']&.strip

        return error_result("Head is required") if head.blank?
        return error_result("Front is required") if front_html.blank?

        # Get optional fields
        back_html = card_data['back']&.strip
        note = card_data['note']&.strip

        # Handle duplicate card heads by adding suffix
        original_head = head
        head = generate_unique_head(head, pile)

        # Create the card with automatic values
        card = pile.cards.build(
          head: head,
          note: note,
          published: true
        )

        # Set rich text content (HTML)
        card.front = front_html
        card.back = back_html if back_html.present?

        if card.save
          # Track if the name was changed for reporting
          was_renamed = head != original_head
          { success: true, was_renamed: was_renamed, original_head: original_head, new_head: head }
        else
          error_result("Validation failed: #{card.errors.full_messages.join(', ')}")
        end

      rescue StandardError => e
        Rails.logger.error("[JsonImportService] unexpected #{e.class} while processing card #{card_number}")
        error_result("Card processing failed: #{e.message}")
      end
    end

    def generate_unique_head(head, pile)
      return head unless pile.cards.where("unicode_lower(head) = ?", head.downcase).exists?

      suffix = 2
      loop do
        new_head = "#{head} (#{suffix})"
        unless pile.cards.where("unicode_lower(head) = ?", new_head.downcase).exists?
          return new_head
        end
        suffix += 1
      end
    end

    def error_result(message)
      {
        success: false,
        error: message,
      }
    end
  end
end
