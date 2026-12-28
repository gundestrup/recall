# frozen_string_literal: true

# Service for exporting piles and their cards to JSON format with rich text support
class JsonExportService
  class << self
    def export_pile(pile, cards = nil)
      # Use provided cards or default to all pile cards
      cards_to_export = cards || pile.cards

      {
        pile: {
          name: pile.name,
          description: pile.description,
          category: pile.category.name,
          published: pile.published,
          cards_count: cards_to_export.count,
        },
        cards: cards_to_export.by_position.map do |card|
          {
            head: card.head,
            front: rich_text_to_html(card.front),
            back: rich_text_to_html(card.back),
            note: card.note,
            position: card.position,
            published: card.published,
          }
        end,
      }.to_json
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
