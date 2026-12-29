require "test_helper"

class XmlExportServiceTest < ActiveSupport::TestCase
  fixtures :users, :categories, :category_types

  def setup
    @user = users(:one)
    @category = categories(:one)
    @pile = @category.piles.create!(
      name: "Export Pile",
      description: "Test export description",
      user: @user,
      published: true
    )

    @card1 = @pile.cards.create!(head: "Card One", position: 1, published: true)
    @card1.front.update(body: "Front content one")
    @card1.back.update(body: "Back content one")

    @card2 = @pile.cards.create!(head: "Card Two", position: 2, published: true)
    @card2.front.update(body: "Front content two")
    # card2 has no back content set
  end

  test "exports pile to valid XML with declaration" do
    xml = XmlExportService.export_pile(@pile)

    assert_includes xml, "<?xml"
    assert_includes xml, "<pile>"
    assert_includes xml, "</pile>"
  end

  test "exports pile metadata correctly" do
    xml = XmlExportService.export_pile(@pile)

    assert_includes xml, "<name>Export Pile</name>"
    assert_includes xml, "<description>Test export description</description>"
    assert_includes xml, categories(:one).name
    assert_includes xml, "<published>true</published>"
    assert_includes xml, "<cards_count>2</cards_count>"
  end

  test "exports all cards by position order" do
    xml = XmlExportService.export_pile(@pile)

    assert_includes xml, "Card One"
    assert_includes xml, "Card Two"
    # Card One (position 1) should appear before Card Two (position 2)
    assert_operator xml.index("Card One"), :<, xml.index("Card Two")
  end

  test "exports card rich text front and back content" do
    xml = XmlExportService.export_pile(@pile)

    assert_includes xml, "Front content one"
    assert_includes xml, "Back content one"
    assert_includes xml, "Front content two"
  end

  test "exports card position and published fields" do
    xml = XmlExportService.export_pile(@pile)

    assert_includes xml, "<position>1</position>"
    assert_includes xml, "<position>2</position>"
    assert_includes xml, "<published>true</published>"
  end

  test "exports an empty cards collection when no cards are selected" do
    xml = XmlExportService.export_pile(@pile, @pile.cards.none)

    assert_includes xml, "<cards_count>0</cards_count>"
    assert_includes xml, "<cards>\n  </cards>"
    assert_not_includes xml, "<card>"
  end

  test "exports only specified cards when cards argument is provided" do
    xml = XmlExportService.export_pile(@pile, @pile.cards.where(id: @card1.id))

    assert_includes xml, "Card One"
    assert_not_includes xml, "Card Two"
    assert_includes xml, "<cards_count>1</cards_count>"
  end

  test "exports nil rich text as empty elements" do
    document = Nokogiri::XML(XmlExportService.export_pile(@pile))

    assert_equal "", document.at_xpath("/pile/cards/card[2]/back").text.strip
  end

  test "exports special characters and exact parsed output" do
    @pile.update!(description: 'Description with <tags> & "quotes"')
    @card1.update!(head: 'Head <&> "quoted"')
    @card1.front.update(body: 'Front <tag> & "quoted"')
    @card1.back.update(body: 'Back <tag> & "quoted"')

    document = Nokogiri::XML(XmlExportService.export_pile(@pile))
    cards = document.xpath("/pile/cards/card")

    assert_equal "1.0", document.version
    assert_equal(
      {
        "name" => "Export Pile",
        "description" => 'Description with <tags> & "quotes"',
        "category" => categories(:one).name,
        "published" => "true",
        "cards_count" => "2",
      },
      document.xpath("/pile/metadata/*").to_h { |node| [ node.name, node.text ] }
    )
    assert_equal(
      [
        {
          "head" => 'Head <&> "quoted"',
          "front" => "<div class=\"trix-content\">\n  Front  &amp; \"quoted\"\n</div>",
          "back" => "<div class=\"trix-content\">\n  Back  &amp; \"quoted\"\n</div>",
          "note" => "",
          "position" => "1",
          "published" => "true",
        },
        {
          "head" => "Card Two",
          "front" => "<div class=\"trix-content\">\n  Front content two\n</div>",
          "back" => "",
          "note" => "",
          "position" => "2",
          "published" => "true",
        },
      ],
      cards.map { |card| card.element_children.to_h { |node| [ node.name, node.text.strip ] } }
    )
  end

  test "rich text conversion falls back from body to plain text to the object itself" do
    with_body = Struct.new(:body).new("<div>html body</div>")
    plain_only = Struct.new(:to_plain_text).new("plain text")

    assert_equal "", XmlExportService.send(:rich_text_to_html, nil)
    assert_equal "<div>html body</div>", XmlExportService.send(:rich_text_to_html, with_body)
    assert_equal "plain text", XmlExportService.send(:rich_text_to_html, plain_only)
    assert_equal "just a string", XmlExportService.send(:rich_text_to_html, Object.new.tap { |o| o.define_singleton_method(:to_s) { "just a string" } })
  end
end
