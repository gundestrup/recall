require "test_helper"

class XmlImportServiceTest < ActiveSupport::TestCase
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
    @pile = categories(:one).piles.create!(name: "XML Import Pile", user: @user)
  end

  test "imports valid cards from XML with front and back content" do
    xml = <<~XML
      <?xml version="1.0" encoding="UTF-8"?>
      <pile>
        <cards>
          <card>
            <head>Imported Card 1</head>
            <front>Front content 1</front>
            <back>Back content 1</back>
            <note>Note 1</note>
          </card>
          <card>
            <head>Imported Card 2</head>
            <front>Front content 2</front>
          </card>
        </cards>
      </pile>
    XML

    result = XmlImportService.import_cards(xml, @pile, @user)

    assert result[:success]
    assert_equal 2, result[:imported_count]
    assert_equal 0, result[:skipped_count]
    assert_equal 0, result[:renamed_count]
    assert_equal [], result[:renamed_cards]
    assert_equal [], result[:errors]
  end

  test "preserves rich text contained in CDATA" do
    xml = <<~XML
      <pile>
        <cards>
          <card>
            <head>Rich text card</head>
            <front><![CDATA[<p>Front with <strong>rich text</strong></p>]]></front>
            <back><![CDATA[<p>Back content</p>]]></back>
          </card>
        </cards>
      </pile>
    XML

    result = XmlImportService.import_cards(xml, @pile, @user)
    card = @pile.cards.find_by!(head: "Rich text card")

    assert result[:success]
    assert_includes card.front.body.to_html, "<strong>rich text</strong>"
    assert_includes card.back.body.to_html, "Back content"
  end

  test "returns error when XML has parse errors" do
    fake_doc = Object.new
    def fake_doc.errors
      [ Nokogiri::XML::SyntaxError.new("Premature end of data") ]
    end

    with_stubbed_method(Nokogiri, :XML, ->(_) { fake_doc }) do
      result = XmlImportService.import_cards("<pile/>", @pile, @user)

      assert_not result[:success]
      assert_match(/Invalid XML/, result[:error])
    end
  end

  test "returns error when no cards found in XML" do
    xml = "<pile><cards></cards></pile>"

    result = XmlImportService.import_cards(xml, @pile, @user)

    assert_not result[:success]
    assert_match(/No cards found/, result[:error])
  end

  test "skips card with missing head" do
    xml = <<~XML
      <pile>
        <cards>
          <card>
            <front>Front content</front>
          </card>
          <card>
            <head>Valid Card</head>
            <front>Front content</front>
          </card>
        </cards>
      </pile>
    XML

    result = XmlImportService.import_cards(xml, @pile, @user)

    assert result[:success]
    assert_equal 1, result[:imported_count]
    assert_equal 1, result[:skipped_count]
    assert_match(/Head is required/, result[:errors].first)
  end

  test "skips card with missing front" do
    xml = <<~XML
      <pile>
        <cards>
          <card>
            <head>Card Without Front</head>
          </card>
        </cards>
      </pile>
    XML

    result = XmlImportService.import_cards(xml, @pile, @user)

    assert_not result[:success]
    assert_equal 0, result[:imported_count]
    assert_equal 1, result[:skipped_count]
    assert_match(/Front is required/, result[:errors].first)
  end

  test "renames duplicate card heads with suffix" do
    @pile.cards.create!(head: "Duplicate", front: "Existing", position: 1, published: true)

    xml = <<~XML
      <pile>
        <cards>
          <card>
            <head>Duplicate</head>
            <front>New content</front>
          </card>
        </cards>
      </pile>
    XML

    result = XmlImportService.import_cards(xml, @pile, @user)

    assert result[:success]
    assert_equal 1, result[:imported_count]
    assert_equal 1, result[:renamed_count]
    assert_equal "Duplicate", result[:renamed_cards].first[:original]
    assert_equal "Duplicate (2)", result[:renamed_cards].first[:new]
  end

  test "increments suffix when multiple duplicates exist" do
    @pile.cards.create!(head: "Dup", front: "1", position: 1, published: true)
    @pile.cards.create!(head: "Dup (2)", front: "2", position: 2, published: true)

    xml = <<~XML
      <pile>
        <cards>
          <card>
            <head>Dup</head>
            <front>3</front>
          </card>
        </cards>
      </pile>
    XML

    result = XmlImportService.import_cards(xml, @pile, @user)

    assert result[:success]
    assert_equal 1, result[:renamed_count]
    assert_equal "Dup (3)", result[:renamed_cards].first[:new]
  end

  test "handles Nokogiri XML syntax error" do
    with_stubbed_method(Nokogiri, :XML, ->(_content) { raise Nokogiri::XML::SyntaxError, "syntax error" }) do
      result = XmlImportService.import_cards("<pile/>", @pile, @user)

      assert_not result[:success]
      assert_match(/Invalid XML format/, result[:error])
    end
  end

  test "rolls back all cards when an unexpected card failure occurs" do
    xml = <<~XML
      <pile>
        <cards>
          <card>
            <head>First card</head>
            <front>First front</front>
          </card>
          <card>
            <head>Second card</head>
            <front>Second front</front>
          </card>
        </cards>
      </pile>
    XML

    save_calls = 0
    original_save = Card.instance_method(:save)
    Card.define_method(:save) do |*args, **kwargs|
      save_calls += 1
      raise "simulated card failure" if save_calls == 2

      original_save.bind_call(self, *args, **kwargs)
    end

    result = XmlImportService.import_cards(xml, @pile, @user)

    assert_not result[:success]
    assert_match(/Processing failed/, result[:error])
    assert_equal 0, @pile.cards.count
  ensure
    Card.define_method(:save, original_save) if original_save
  end

  test "handles generic processing error" do
    fake_doc = Object.new
    def fake_doc.errors; []; end
    def fake_doc.xpath(*); raise StandardError, "secret xpath details"; end
    logger = CapturingLogger.new

    with_stubbed_method(Rails, :logger, -> { logger }) do
      with_stubbed_method(Nokogiri, :XML, ->(_) { fake_doc }) do
        result = XmlImportService.import_cards("<pile/>", @pile, @user)

        assert_not result[:success]
        assert_match(/Processing failed/, result[:error])
      end
    end

    assert_equal [ "[XmlImportService] unexpected StandardError during import" ], logger.messages
    refute_includes logger.messages.first, "secret xpath details"
  end

  test "handles card processing failure with nil pile" do
    xml = <<~XML
      <pile>
        <cards>
          <card>
            <head>Test</head>
            <front>Front</front>
          </card>
        </cards>
      </pile>
    XML

    result = XmlImportService.import_cards(xml, nil, @user)

    assert_not result[:success]
    assert_equal 0, result[:imported_count]
    assert_equal 1, result[:skipped_count]
    assert_match(/Card processing failed/, result[:errors].first)
  end

  test "skips card when save fails due to validation error" do
    long_head = "a" * 201
    xml = <<~XML
      <pile>
        <cards>
          <card>
            <head>#{long_head}</head>
            <front>Front content</front>
          </card>
        </cards>
      </pile>
    XML

    result = XmlImportService.import_cards(xml, @pile, @user)

    assert_not result[:success]
    assert_equal 0, result[:imported_count]
    assert_equal 1, result[:skipped_count]
    assert_match(/Validation failed/, result[:errors].first)
  end

  test "skips cards whose required fields contain only whitespace" do
    xml = <<~XML
      <pile>
        <cards>
          <card>
            <head>   </head>
            <front>Front content</front>
          </card>
          <card>
            <head>Valid card</head>
            <front>   </front>
          </card>
        </cards>
      </pile>
    XML

    result = XmlImportService.import_cards(xml, @pile, @user)

    assert_not result[:success]
    assert_equal 0, result[:imported_count]
    assert_equal 2, result[:skipped_count]
    assert_equal [ "Card 1: Head is required", "Card 2: Front is required" ], result[:errors]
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
