require "test_helper"

class CsvExportServiceTest < ActiveSupport::TestCase
  CardDouble = Struct.new(:head, :front, :back, :note)
  CardsDouble = Struct.new(:cards) do
    def by_position
      cards.sort_by(&:head)
    end
  end
  PileDouble = Struct.new(:cards)
  RichTextDouble = Struct.new(:text) do
    def to_plain_text
      text
    end
  end

  test "exports pile cards in CSV format using the pile cards by default" do
    first_card = CardDouble.new(
      "Question, one",
      RichTextDouble.new("Front \"one\""),
      RichTextDouble.new("Back one"),
      "A note"
    )
    second_card = CardDouble.new("Question two", nil, nil, nil)
    pile = PileDouble.new(CardsDouble.new([ second_card, first_card ]))

    csv = CSV.parse(CsvExportService.export_pile(pile))

    assert_equal [ "head", "front", "back", "note" ], csv.first
    assert_equal [ "Question two", "", "", "" ], csv[1]
    assert_equal [ "Question, one", "Front \"one\"", "Back one", "A note" ], csv[2]
  end

  test "exports only the provided cards and preserves their by-position order" do
    pile_card = CardDouble.new("Not exported", RichTextDouble.new("unused"), RichTextDouble.new("unused"), "unused")
    provided_card = CardDouble.new("Provided", RichTextDouble.new("front"), RichTextDouble.new("back"), "note")
    pile = PileDouble.new(CardsDouble.new([ pile_card ]))
    provided_cards = CardsDouble.new([ provided_card ])

    csv = CSV.parse(CsvExportService.export_pile(pile, provided_cards))

    assert_equal 2, csv.length
    assert_equal [ "Provided", "front", "back", "note" ], csv.last
  end

  test "returns an empty CSV with headers when there are no cards" do
    pile = PileDouble.new(CardsDouble.new([]))

    assert_equal "head,front,back,note\n", CsvExportService.export_pile(pile)
  end

  test "exports special characters and multibyte text through the public interface" do
    card = CardDouble.new(
      "Question, café 日本語",
      RichTextDouble.new("Answer with \"quotes\""),
      RichTextDouble.new("Back with\nnewlines"),
      "Note, too",
    )

    csv = CSV.parse(CsvExportService.export_pile(PileDouble.new(CardsDouble.new([ card ]))))

    assert_equal [ "Question, café 日本語", "Answer with \"quotes\"", "Back with\nnewlines", "Note, too" ], csv.last
  end

  test "sanitizes spreadsheet formula prefixes in exported fields" do
    card = CardDouble.new(
      "=HYPERLINK(\"https://example.com\")",
      RichTextDouble.new("+SUM(A1:A2)"),
      RichTextDouble.new("-10"),
      "@command",
    )

    csv = CSV.parse(CsvExportService.export_pile(PileDouble.new(CardsDouble.new([ card ]))))

    assert_equal [
      "'=HYPERLINK(\"https://example.com\")",
      "'+SUM(A1:A2)",
      "'-10",
      "'@command",
    ], csv.last
  end
end
