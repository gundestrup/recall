require "test_helper"

class JsonImportServiceTest < ActiveSupport::TestCase
  class CapturingLogger
    attr_reader :messages

    def initialize
      @messages = []
    end

    def error(message)
      @messages << message
    end
  end

  fixtures :users, :categories, :category_types, :piles

  def setup
    @user = users(:one)
    @pile = categories(:one).piles.create!(name: "JSON Import Pile", user: @user)
  end

  test "a byte order mark at the start of the file is ignored" do
    json = "\uFEFF#{{ cards: [ { head: "Marked", front: "Æble" } ] }.to_json}"

    result = JsonImportService.import_cards(json.b, @pile, @user)

    assert result[:success], result.inspect
    assert_equal "Æble", @pile.cards.find_by!(head: "Marked").front.to_plain_text
  end

  test "imports valid cards from JSON with front and back content" do
    json = {
      cards: [
        { head: "JSON Card 1", front: "Front content 1", back: "Back content 1", note: "Note 1" },
        { head: "JSON Card 2", front: "Front content 2" },
      ],
    }.to_json

    result = JsonImportService.import_cards(json, @pile, @user)

    assert result[:success]
    assert_equal 2, result[:imported_count]
    assert_equal 0, result[:skipped_count]
    assert_equal 0, result[:renamed_count]
    assert_equal [], result[:renamed_cards]
    assert_equal [], result[:errors]
  end

  test "rolls back all cards when a later card fails during processing" do
    json = {
      cards: [
        { head: "Imported before failure", front: "Front content" },
        42,
      ],
    }.to_json

    result = JsonImportService.import_cards(json, @pile, @user)

    assert_not result[:success]
    assert_equal 0, result[:imported_count]
    assert_equal 0, result[:skipped_count]
    assert_equal 0, @pile.cards.count
    assert_match(/Card 2: Card processing failed/, result[:errors].first)
  end

  test "returns error for invalid JSON format" do
    result = JsonImportService.import_cards("{invalid json}", @pile, @user)

    assert_not result[:success]
    assert_match(/Invalid JSON format/, result[:error])
  end

  test "returns error when no cards found in JSON" do
    json = { cards: [] }.to_json

    result = JsonImportService.import_cards(json, @pile, @user)

    assert_not result[:success]
    assert_match(/No cards found/, result[:error])
  end

  test "returns error when cards key is missing" do
    json = { other: "data" }.to_json

    result = JsonImportService.import_cards(json, @pile, @user)

    assert_not result[:success]
    assert_match(/No cards found/, result[:error])
  end

  test "skips card with missing head" do
    json = {
      cards: [
        { front: "Front content" },
        { head: "Valid Card", front: "Front content" },
      ],
    }.to_json

    result = JsonImportService.import_cards(json, @pile, @user)

    assert result[:success]
    assert_equal 1, result[:imported_count]
    assert_equal 1, result[:skipped_count]
    assert_match(/Head is required/, result[:errors].first)
  end

  test "skips card with missing front" do
    json = {
      cards: [
        { head: "Card Without Front" },
      ],
    }.to_json

    result = JsonImportService.import_cards(json, @pile, @user)

    assert_not result[:success]
    assert_equal 0, result[:imported_count]
    assert_equal 1, result[:skipped_count]
    assert_match(/Front is required/, result[:errors].first)
  end

  test "renames duplicate card heads with suffix" do
    @pile.cards.create!(head: "Duplicate", front: "Existing", position: 1, published: true)

    json = {
      cards: [
        { head: "Duplicate", front: "New content" },
      ],
    }.to_json

    result = JsonImportService.import_cards(json, @pile, @user)

    assert result[:success]
    assert_equal 1, result[:imported_count]
    assert_equal 1, result[:renamed_count]
    assert_equal "Duplicate", result[:renamed_cards].first[:original]
    assert_equal "Duplicate (2)", result[:renamed_cards].first[:new]
  end

  test "increments suffix when multiple duplicates exist" do
    @pile.cards.create!(head: "Dup", front: "1", position: 1, published: true)
    @pile.cards.create!(head: "Dup (2)", front: "2", position: 2, published: true)

    json = {
      cards: [
        { head: "Dup", front: "3" },
      ],
    }.to_json

    result = JsonImportService.import_cards(json, @pile, @user)

    assert result[:success]
    assert_equal 1, result[:renamed_count]
    assert_equal "Dup (3)", result[:renamed_cards].first[:new]
  end

  test "handles generic processing error" do
    logger = CapturingLogger.new

    with_stubbed_method(Rails, :logger, -> { logger }) do
      with_stubbed_method(JSON, :parse, ->(_) { raise StandardError, "secret parse details" }) do
        result = JsonImportService.import_cards("{}", @pile, @user)

        assert_not result[:success]
        assert_match(/Processing failed/, result[:error])
      end
    end

    assert_equal [ "[JsonImportService] unexpected StandardError during import" ], logger.messages
    refute_includes logger.messages.first, "secret parse details"
  end

  test "handles card processing failure with nil pile" do
    json = {
      cards: [
        { head: "Test", front: "Front" },
      ],
    }.to_json

    result = JsonImportService.import_cards(json, nil, @user)

    assert_not result[:success]
    assert_equal 0, result[:imported_count]
    assert_equal 1, result[:skipped_count]
    assert_match(/Card processing failed/, result[:errors].first)
  end

  test "skips card when save fails due to validation error" do
    long_head = "a" * 201
    json = {
      cards: [
        { head: long_head, front: "Front content" },
      ],
    }.to_json

    result = JsonImportService.import_cards(json, @pile, @user)

    assert_not result[:success]
    assert_equal 0, result[:imported_count]
    assert_equal 1, result[:skipped_count]
    assert_match(/Validation failed/, result[:errors].first)
  end

  test "strips imported fields and preserves rich text and optional values" do
    json = {
      cards: [
        {
          head: "  Trimmed head  ",
          front: "  <p>Front</p>  ",
          back: "  <p>Back</p>  ",
          note: "  A note  ",
        },
      ],
    }.to_json

    result = JsonImportService.import_cards(json, @pile, @user)
    card = @pile.cards.find_by!(head: "Trimmed head")

    assert result[:success]
    assert_equal "Trimmed head", card.head
    assert_equal "A note", card.note
    assert_includes card.front.to_s, "<p>Front</p>"
    assert_includes card.back.to_s, "<p>Back</p>"
  end

  test "treats duplicate heads case insensitively" do
    @pile.cards.create!(head: "Existing", front: "Original", position: 1, published: true)

    result = JsonImportService.import_cards(
      { cards: [ { head: "existing", front: "Replacement" } ] }.to_json,
      @pile,
      @user
    )

    assert result[:success]
    assert_equal "existing (2)", result[:renamed_cards].first[:new]
  end

  private

  def with_stubbed_method(klass, method_name, implementation)
    original = klass.method(method_name)
    klass.define_singleton_method(method_name, &implementation)
    yield
  ensure
    klass.define_singleton_method(method_name, original)
  end
end
