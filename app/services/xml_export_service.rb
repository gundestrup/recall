# frozen_string_literal: true

# Service for exporting piles and their cards to XML format with rich text support
class XmlExportService
  require 'builder'

  class << self
    def export_pile(pile, cards = nil)
      # Use provided cards or default to all pile cards
      cards_to_export = cards || pile.cards

      xml = Builder::XmlMarkup.new(indent: 2)
      xml.instruct! :xml, version: "1.0", encoding: "UTF-8"

      xml.pile do
        xml.metadata do
          xml.name pile.name
          xml.description pile.description
          xml.category pile.category.name
          xml.published pile.published
          xml.cards_count cards_to_export.count
        end

        xml.cards do
          cards_to_export.by_position.each do |card|
            xml.card do
              xml.head card.head
              xml.front do
                xml.cdata! rich_text_to_html(card.front)
              end
              xml.back do
                xml.cdata! rich_text_to_html(card.back)
              end
              xml.note card.note
              xml.position card.position
              xml.published card.published
            end
          end
        end
      end
    end

    private

    def rich_text_to_html(rich_text)
      return '' if rich_text.nil?

      # Get the body content from ActionText, avoiding layout rendering
      if rich_text.respond_to?(:body)
        rich_text.body.to_s
      elsif rich_text.respond_to?(:to_plain_text)
        # Fallback to plain text if body not available
        rich_text.to_plain_text
      else
        rich_text.to_s
      end
    end
  end
end
