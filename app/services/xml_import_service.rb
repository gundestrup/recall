# frozen_string_literal: true

# Service for importing cards from XML files into piles with rich text support
class XmlImportService
  require 'nokogiri'

  class << self
    def import_cards(xml_content, pile, user)
      result = {
        success: false,
        imported_count: 0,
        skipped_count: 0,
        renamed_count: 0,
        renamed_cards: [],
        errors: [],
      }

      begin
        doc = Nokogiri::XML(xml_content)

        # Check for parsing errors
        if doc.errors.any?
          return error_result("Invalid XML: #{doc.errors.first.message}")
        end

        cards = doc.xpath('//pile/cards/card')
        return error_result("No cards found in XML") if cards.empty?

        # Process each card as one unit so an unexpected failure cannot leave a partial import.
        process_cards = proc do
          cards.each_with_index do |card_node, index|
            card_result = process_card_node(card_node, pile, user, index + 1)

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
            end
          end
        end

        pile ? pile.cards.transaction { process_cards.call } : process_cards.call

        result[:success] = result[:imported_count] > 0
        result

      rescue Nokogiri::XML::SyntaxError => e
        error_result("Invalid XML format: #{e.message}")
      rescue StandardError => e
        Rails.logger.error("[XmlImportService] unexpected #{e.class} during import")
        error_result("Processing failed: #{e.message}")
      end
    end

    private

    def process_card_node(card_node, pile, user, card_number)
      return error_result("Card processing failed: Pile is required") if pile.nil?

      # Extract and validate required fields
      head = card_node.at_xpath('head')&.text&.strip
      front_html = card_node.at_xpath('front')&.text&.strip

      return error_result("Head is required") if head.blank?
      return error_result("Front is required") if front_html.blank?

      # Get optional fields
      back_html = card_node.at_xpath('back')&.text&.strip
      note = card_node.at_xpath('note')&.text&.strip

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
