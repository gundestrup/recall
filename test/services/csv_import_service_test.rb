require "test_helper"

class CsvImportServiceTest < ActiveSupport::TestCase
  class CapturingLogger
    attr_reader :messages

    def initialize
      @messages = []
    end

    def error(message)
      @messages << message
    end
  end

  class FakeErrors
    def initialize(message = "invalid")
      @message = message
    end

    def full_messages
      [ @message ]
    end
  end

  class FakeCard
    attr_accessor :front, :back, :errors
    attr_reader :attributes
    attr_writer :attributes

    def initialize(save_result: true, error: "invalid", save_exception: nil)
      @save_result = save_result
      @save_exception = save_exception
      @errors = FakeErrors.new(error)
      @attributes = {}
    end

    def save
      raise @save_exception if @save_exception

      @save_result
    end
  end

  class FakeCards
    def initialize(existing_heads: [], card: nil, cards: nil, where_results: {})
      @existing_heads = existing_heads
      @cards_to_build = cards || [ card || FakeCard.new ]
      @where_results = where_results
      @queries = []
      @built_cards = []
    end

    attr_reader :queries

    def where(query, value)
      @queries << value
      ExistsResult.new(@where_results.fetch(value, @existing_heads.any? { |head| head.casecmp?(value) }))
    end

    def build(attributes)
      card = @cards_to_build.shift || FakeCard.new
      card.attributes = attributes if card.respond_to?(:attributes=)
      @built_cards << card
      card
    end

    class ExistsResult
      def initialize(value)
        @value = value
      end

      def exists?
        @value
      end
    end
  end

  class FakePile
    attr_reader :cards

    def initialize(cards)
      @cards = cards
    end

    def transaction
      built_count = cards.instance_variable_get(:@built_cards).length
      yield
    rescue ActiveRecord::Rollback
      cards.instance_variable_get(:@built_cards).slice!(built_count..)
    end
  end

  def setup
    @user = Object.new
  end

  test "a byte order mark, which Excel adds to its UTF-8 files, is ignored" do
    pile = Pile.find_by!(published: true)
    result = CsvImportService.import_cards("\uFEFFhead,front\nMarked,Æble\n".b, pile, @user)

    assert result[:success], result.inspect
    assert_equal "Æble", pile.cards.find_by!(head: "Marked").front.to_plain_text
  end

  test "imports optional fields, detects separators, and reports renamed cards" do
    card = FakeCard.new
    cards = FakeCards.new(existing_heads: [ "Known" ], card: card)
    pile = FakePile.new(cards)

    result = CsvImportService.import_cards(<<~CSV, pile, @user)
      HEAD;FRONT;BACK;NOTE
      Known; answer ; detailed back ; a note
      Fresh;another answer;;
    CSV

    assert result[:success]
    assert_equal 2, result[:imported_count]
    assert_equal 1, result[:renamed_count]
    assert_equal [ { original: "Known", new: "Known (2)" } ], result[:renamed_cards]
    assert_equal "answer", cards.instance_variable_get(:@built_cards).first.front
    assert_equal "detailed back", cards.instance_variable_get(:@built_cards).first.back
    assert_equal "another answer", cards.instance_variable_get(:@built_cards).last.front
    assert_nil cards.instance_variable_get(:@built_cards).last.back
    assert_equal true, cards.instance_variable_get(:@built_cards).last.attributes[:published]
    assert_equal "a note", cards.instance_variable_get(:@built_cards).first.attributes[:note]
  end

  test "handles empty, missing headers, malformed, and all-skipped imports" do
    pile = FakePile.new(FakeCards.new(card: FakeCard.new))

    empty = CsvImportService.import_cards("\n", pile, @user)
    assert_equal "Empty CSV file", empty[:error]

    missing = CsvImportService.import_cards("head,back\nA,B\n", pile, @user)
    assert_equal "Missing required headers: front", missing[:error]

    malformed = CsvImportService.import_cards(%q(head,front
"unterminated), pile, @user)
    assert_equal "Processing failed: Unclosed quoted field in line 2.", malformed[:error]

    skipped = CsvImportService.import_cards("head,front\n,valid\nvalid,\n", pile, @user)
    assert_equal false, skipped[:success]
    assert_equal 0, skipped[:imported_count]
    assert_equal 2, skipped[:skipped_count]
    assert_equal [ "Row 2: Head is required", "Row 3: Front is required" ], skipped[:errors]
  end

  test "logs unexpected import exceptions with class and context" do
    logger = CapturingLogger.new

    with_stubbed_method(Rails, :logger, -> { logger }) do
      with_stubbed_method(CSV, :parse, ->(*) { raise RuntimeError, "secret import details" }) do
        result = CsvImportService.import_cards("head,front\nHead,Front\n", FakePile.new(FakeCards.new), @user)

        assert_match(/Processing failed/, result[:error])
      end
    end

    assert_equal [ "[CsvImportService] unexpected RuntimeError during import" ], logger.messages
    refute_includes logger.messages.first, "secret import details"
  end

  test "reports validation failures and row processing exceptions" do
    invalid_card = FakeCard.new(save_result: false, error: "Head has already been taken")
    invalid_pile = FakePile.new(FakeCards.new(card: invalid_card))
    result = CsvImportService.import_cards("head,front\nHead,Front\n", invalid_pile, @user)
    assert_equal "Row 2: Validation failed: Head has already been taken", result[:errors].first

    raising_cards = FakeCards.new(card: FakeCard.new)
    raising_cards.define_singleton_method(:build) { |_attributes| raise "build exploded" }
    raising_pile = FakePile.new(raising_cards)
    result = CsvImportService.import_cards("head,front\nHead,Front\n", raising_pile, @user)
    assert_equal "Row 2: Row processing failed: build exploded", result[:errors].first
  end

  test "rolls back all cards when a later row fails during processing" do
    cards = FakeCards.new(cards: [
      FakeCard.new,
      FakeCard.new(save_exception: RuntimeError.new("database unavailable")),
    ])
    pile = FakePile.new(cards)

    result = CsvImportService.import_cards("head,front\nFirst,Answer\nSecond,Answer\n", pile, @user)

    assert_equal false, result[:success]
    assert_equal 0, result[:imported_count]
    assert_equal 0, cards.instance_variable_get(:@built_cards).length
    assert_equal "Processing failed: database unavailable", result[:error]
  end

  test "increments duplicate suffixes until a unique head is found" do
    card = FakeCard.new
    cards = FakeCards.new(
      existing_heads: [ "Topic", "Topic (2)" ],
      card: card,
    )
    result = CsvImportService.import_cards("head,front\nTopic,Front\n", FakePile.new(cards), @user)

    assert result[:success]
    assert_equal "Topic (3)", result[:renamed_cards].first[:new]
    assert_equal [ "topic", "topic (2)", "topic (3)" ], cards.queries
  end

  private

  def with_stubbed_method(klass, method_name, implementation)
    original = klass.method(method_name)
    klass.define_singleton_method(method_name, &implementation)
    yield
  ensure
    klass.define_singleton_method(method_name, original)
  end

  test "covers private separator fallback and error result" do
    service = CsvImportService
    original_max_by = Array.instance_method(:max_by)
    Array.define_method(:max_by) { |_block = nil| nil }
    assert_equal ",", service.send(:detect_separator, "")
    assert_equal({ success: false, error: "example" }, service.send(:error_result, "example"))
  ensure
    Array.define_method(:max_by, original_max_by)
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
