require "test_helper"

class FeedsControllerTest < ActionDispatch::IntegrationTest
  fixtures :users, :categories, :piles, :cards, :category_types

  include SharedTestHelper
  include Devise::Test::IntegrationHelpers

  def setup
    setup_authenticated_user
    setup_test_data

    # Create unpublished test data
    @unpublished_category = Category.create!(
      name: "Unpublished Category",
      category_type: @category.category_type,
      published: false
    )
    @unpublished_pile = @unpublished_category.piles.create!(
      name: "Unpublished Pile",
      user: @user,
      published: false
    )

    # Create more recent piles for testing
    @recent_pile = @category.piles.create!(
      name: "Recent Pile",
      user: @user,
      published: true,
      created_at: 1.hour.ago
    )
    @old_pile = @category.piles.create!(
      name: "Old Pile",
      user: @user,
      published: true,
      created_at: 2.days.ago
    )
    @no_description_pile = @category.piles.create!(
      name: "No Description Pile",
      user: @user,
      published: true,
      description: nil
    )
  end

  test "index is publicly accessible and renders feed links" do
    get feeds_path

    assert_response :success
    assert_includes response.body, "Feeds"
    assert_includes response.body, feeds_path(format: :rss)
    assert_includes response.body, category_feeds_path(id: @category.id, format: :json)
    assert_includes response.body, @category.name
  end

  test "index JSON contains published entries and safe feed fields" do
    get feeds_path(format: :json)

    assert_response :success
    assert_equal "application/json", response.media_type

    feed = JSON.parse(response.body).fetch("feed")
    assert_equal "Latest Piles", feed.fetch("title")
    entries = feed.fetch("entries")
    entry_ids = entries.map { |entry| entry.fetch("id") }

    assert_includes entry_ids, @pile.id
    assert_includes entry_ids, @recent_pile.id
    assert_includes entry_ids, @old_pile.id
    assert_includes entry_ids, @no_description_pile.id
    assert_not_includes entry_ids, @unpublished_pile.id

    entry = entries.find { |candidate| candidate.fetch("id") == @pile.id }
    assert_equal @pile.name, entry.fetch("title")
    assert_equal "No description", entry.fetch("description")
    assert_equal @user.display_name, entry.fetch("author")
    assert_equal @category.name, entry.fetch("category")
    assert_equal category_pile_url(@category, @pile), entry.fetch("link")
    assert_equal @pile.cards_count, entry.fetch("cards_count")
    assert_equal %w[author cards_count category description id link published title updated], entry.keys.sort
  end

  test "index XML contains the feed title and entry content" do
    get feeds_path(format: :xml)

    assert_response :success
    assert_equal "application/xml", response.media_type

    document = Nokogiri::XML(response.body)
    assert_equal "feed", document.root.name
    assert_equal "Latest Piles", document.at_xpath("/feed/title").text
    entry = document.xpath("//entries/entry").find { |candidate| candidate.at_xpath("title").text == @pile.name }
    assert entry, "expected XML entry for #{@pile.name}"
    assert_equal "No description", entry.at_xpath("description").text
    assert_equal category_pile_url(@category, @pile), entry.at_xpath("link").text
  end

  test "index RSS contains valid channel and published item content" do
    get feeds_path(format: :rss)

    assert_response :success
    assert_equal "application/rss+xml", response.media_type

    document = Nokogiri::XML(response.body)
    assert_equal "rss", document.root.name
    assert_equal "iReCALL - Latest Piles", document.at_xpath("/rss/channel/title").text
    assert_equal "Latest piles from iReCALL learning platform", document.at_xpath("/rss/channel/description").text

    item = document.xpath("//channel/item").find { |candidate| candidate.at_xpath("title").text == @pile.name }
    assert item, "expected RSS item for #{@pile.name}"
    assert_equal "No description", item.at_xpath("description").text
    assert_equal category_pile_url(@category, @pile), item.at_xpath("link").text
    assert_equal @user.display_name, item.at_xpath("author").text
    assert_equal @category.name, item.at_xpath("category").text
    assert_empty document.xpath("//channel/item[title='#{@unpublished_pile.name}']")
  end

  test "global JSON feed uses the public route and title" do
    get global_feeds_path(format: :json)

    assert_response :success
    assert_equal "Latest Piles", JSON.parse(response.body).fetch("feed").fetch("title")
    assert_includes response.body, @recent_pile.name
  end

  test "category JSON feed uses the public category route and filters piles" do
    get category_feeds_path(id: @category, format: :json)

    assert_response :success
    feed = JSON.parse(response.body).fetch("feed")
    assert_equal "Latest in #{@category.name}", feed.fetch("title")

    entry_ids = feed.fetch("entries").map { |entry| entry.fetch("id") }
    assert_includes entry_ids, @pile.id
    assert_includes entry_ids, @recent_pile.id
    assert_not_includes entry_ids, @unpublished_pile.id
  end

  test "category RSS contains category-specific item content" do
    get category_feeds_path(id: @category, format: :rss)

    assert_response :success
    assert_equal "application/rss+xml", response.media_type

    document = Nokogiri::XML(response.body)
    assert_equal @category.name, document.at_xpath("//item/category").text
    assert_includes document.xpath("//item/title").map(&:text), @recent_pile.name
    assert_not_includes document.xpath("//item/title").map(&:text), @unpublished_pile.name
  end

  test "category feed returns not found for a missing category" do
    get category_feeds_path(id: "missing-category", format: :json)

    assert_response :not_found
  end

  test "category feed returns not found for an unpublished category" do
    get category_feeds_path(id: @unpublished_category, format: :json)

    assert_response :not_found
  end

  test "a guest's feed may be kept by a shared cache for five minutes" do
    get feeds_path(format: :json)

    assert_response :success
    assert_includes response.headers["Cache-Control"], "public"
    assert_includes response.headers["Cache-Control"], "s-maxage=300"
  end

  test "the feed page of a signed-in user is private" do
    sign_in @user
    get feeds_path

    assert_includes response.body, @user.name
    assert_not_includes response.headers["Cache-Control"].to_s, "public"
  end

  test "a missing category is not kept by a shared cache" do
    get category_feeds_path(id: "missing-category", format: :rss)

    assert_response :not_found
    assert_not_includes response.headers["Cache-Control"].to_s, "public"
  end

  test "RSS dates use the format RSS requires" do
    get feeds_path(format: :rss)

    document = Nokogiri::XML(response.body)
    dates = document.xpath("//pubDate | //lastBuildDate").map(&:text)
    assert_operator dates.size, :>, 1
    dates.each { |date| assert_equal date, Time.rfc2822(date).rfc822 }
    assert_equal Pile.where(name: document.xpath("//item/title").map(&:text)).maximum(:updated_at).to_i,
      Time.rfc2822(document.at_xpath("//lastBuildDate").text).to_i
  end

  test "empty feed handles nil updated timestamp" do
    controller = FeedsController.new
    json = controller.send(:feed_json, Pile.none, "Empty Feed")
    assert_nil json[:feed][:updated]
    assert_empty json[:feed][:entries]

    xml = controller.send(:feed_xml, Pile.none, "Empty Feed")
    assert_includes xml, "<updated nil=\"true\"/>"
  end
end
