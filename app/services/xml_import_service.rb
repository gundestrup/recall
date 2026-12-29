# frozen_string_literal: true

# Service for importing cards from XML files into piles with rich text support
class XmlImportService
  require 'nokogiri'

  class << self
    include CardImport

    def import_cards(xml_content, pile, _user)
      doc = Nokogiri::XML(xml_content)
      return error_result("Invalid XML: #{doc.errors.first.message}") if doc.errors.any?

      cards = doc.xpath('//pile/cards/card')
      return error_result("No cards found in XML") if cards.empty?

      import_nodes(cards, pile)
    rescue Nokogiri::XML::SyntaxError => e
      error_result("Invalid XML format: #{e.message}")
    rescue StandardError => e
      Rails.logger.error("[XmlImportService] unexpected #{e.class} during import")
      error_result("Processing failed: #{e.message}")
    end

    private

    # All cards are one unit, so an unexpected failure cannot leave a partial import.
    def import_nodes(cards, pile)
      result = empty_result
      process_cards = proc do
        cards.each.with_index(1) do |card_node, number|
          tally(result, process_card_node(card_node, pile), "Card #{number}")
        end
      end

      pile ? pile.cards.transaction { process_cards.call } : process_cards.call

      finish(result)
    end

    def process_card_node(card_node, pile)
      return error_result("Card processing failed: Pile is required") if pile.nil?

      save_card(pile, node_text(card_node, 'head'), node_text(card_node, 'front')) do
        { back: node_text(card_node, 'back'), note: node_text(card_node, 'note') }
      end
    end

    def node_text(card_node, name)
      card_node.at_xpath(name)&.text&.strip
    end
  end
end
