# frozen_string_literal: true

require "test_helper"

class CsvRoundTripTest < ActiveSupport::TestCase
  setup do
    @category = Category.create!(name: "Round trip", category_type: category_types(:one), published: true)
    @from = @category.piles.create!(name: "From", user: users(:two), published: true)
    @to = @category.piles.create!(name: "To", user: users(:two), published: true)
  end

  test "texts that look like formulas come back unchanged" do
    [ "-5 degrees", "+45", "=1+1", "@home", "'-5 quoted", "'quoted", "plain" ].each do |text|
      @from.cards.create!(head: text, front: text, back: text, note: text, published: true)
    end

    result = CsvImportService.import_cards(CsvExportService.export_pile(@from), @to, users(:two))

    assert result[:success]
    texts = ->(pile) { pile.cards.by_position.map { |card| [ card.head, card.front_text, card.back_text, card.note ] } }
    assert_equal texts.call(@from), texts.call(@to)
  end

  test "empty columns at the end of a spreadsheet are ignored" do
    result = CsvImportService.import_cards("Head;Front;Back;Note;;\nHeart;Pumps;;;;\n", @to, users(:two))

    assert result[:success], result[:error]
    assert_equal [ "Heart" ], @to.cards.pluck(:head)
  end
end
