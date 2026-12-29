require "test_helper"

class JsonExportServiceTest < ActiveSupport::TestCase
  fixtures :users, :categories, :category_types

  def setup
    @user = users(:one)
    @category = categories(:one)
    @pile = @category.piles.create!(
      name: "JSON Export Pile",
      description: "JSON export description",
      user: @user,
      published: true
    )

    @card1 = @pile.cards.create!(head: "JSON Card One", position: 1, published: true)
    @card1.front.update(body: "JSON front one")
    @card1.back.update(body: "JSON back one")

    @card2 = @pile.cards.create!(head: "JSON Card Two", position: 2, published: true)
    @card2.front.update(body: "JSON front two")
    # card2 has no back content set
  end

  test "exports pile to valid parseable JSON" do
    json = JsonExportService.export_pile(@pile)
    data = JSON.parse(json)

    assert_kind_of Hash, data
    assert data.key?("pile")
    assert data.key?("cards")
  end

  test "exports pile metadata correctly" do
    json = JsonExportService.export_pile(@pile)
    data = JSON.parse(json)

    assert_equal "JSON Export Pile", data["pile"]["name"]
    assert_equal "JSON export description", data["pile"]["description"]
    assert_equal categories(:one).name, data["pile"]["category"]
    assert_equal true, data["pile"]["published"]
    assert_equal 2, data["pile"]["cards_count"]
  end

  test "exports cards in position order" do
    json = JsonExportService.export_pile(@pile)
    data = JSON.parse(json)

    assert_equal 2, data["cards"].length
    assert_equal "JSON Card One", data["cards"].first["head"]
    assert_equal "JSON Card Two", data["cards"].second["head"]
  end

  test "exports card rich text content" do
    json = JsonExportService.export_pile(@pile)
    data = JSON.parse(json)

    assert_includes data["cards"].first["front"], "JSON front one"
    assert_includes data["cards"].first["back"], "JSON back one"
    assert_includes data["cards"].second["front"], "JSON front two"
  end

  test "exports card position and published fields" do
    json = JsonExportService.export_pile(@pile)
    data = JSON.parse(json)

    assert_equal 1, data["cards"].first["position"]
    assert_equal 2, data["cards"].second["position"]
    assert_equal true, data["cards"].first["published"]
  end

  test "exports only specified cards when cards argument is provided" do
    json = JsonExportService.export_pile(@pile, @pile.cards.where(id: @card1.id))
    data = JSON.parse(json)

    assert_equal 1, data["cards"].length
    assert_equal "JSON Card One", data["cards"].first["head"]
    assert_equal 1, data["pile"]["cards_count"]
  end

  test "exports an empty provided card collection" do
    json = JsonExportService.export_pile(@pile, @pile.cards.none)
    data = JSON.parse(json)

    assert_empty data["cards"]
    assert_equal 0, data["pile"]["cards_count"]
  end

  test "exports nil rich text as empty strings" do
    data = JSON.parse(JsonExportService.export_pile(@pile))

    assert_equal "", data["cards"].second["back"]
  end

  test "exports special characters and exact parsed output" do
    @pile.update!(description: 'Description with <tags> & "quotes"')
    @card1.update!(head: 'Head <&> "quoted"')
    @card1.front.update(body: 'Front <tag> & "quoted"')
    @card1.back.update(body: 'Back <tag> & "quoted"')

    data = JSON.parse(JsonExportService.export_pile(@pile))

    assert_equal(
      {
        "pile" => {
          "name" => "JSON Export Pile",
          "description" => 'Description with <tags> & "quotes"',
          "category" => categories(:one).name,
          "published" => true,
          "cards_count" => 2,
        },
        "cards" => [
          {
            "head" => 'Head <&> "quoted"',
            "front" => "<div class=\"trix-content\">\n  Front  &amp; \"quoted\"\n</div>\n",
            "back" => "<div class=\"trix-content\">\n  Back  &amp; \"quoted\"\n</div>\n",
            "note" => nil,
            "position" => 1,
            "published" => true,
          },
          {
            "head" => "JSON Card Two",
            "front" => "<div class=\"trix-content\">\n  JSON front two\n</div>\n",
            "back" => "",
            "note" => nil,
            "position" => 2,
            "published" => true,
          },
        ],
      },
      data
    )
  end

  test "rich text conversion falls back from body to plain text to the object itself" do
    with_body = Struct.new(:body).new("<div>html body</div>")
    plain_only = Struct.new(:to_plain_text).new("plain text")

    assert_equal "", JsonExportService.send(:rich_text_to_html, nil)
    assert_equal "<div>html body</div>", JsonExportService.send(:rich_text_to_html, with_body)
    assert_equal "plain text", JsonExportService.send(:rich_text_to_html, plain_only)
    assert_equal "just a string", JsonExportService.send(:rich_text_to_html, Object.new.tap { |o| o.define_singleton_method(:to_s) { "just a string" } })
  end
end
