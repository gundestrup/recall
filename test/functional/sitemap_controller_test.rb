# frozen_string_literal: true

require "test_helper"

class SitemapControllerTest < ActionDispatch::IntegrationTest
  setup do
    type = CategoryType.create!(name: "Sitemap type", published: true)
    @category = Category.create!(name: "Sitemap category", category_type: type, published: true)
    @pile = @category.piles.create!(name: "Sitemap pile", user: users(:two), published: true)
    @card = @pile.cards.create!(head: "Sitemap card", front: "front", published: true)

    @draft_category = Category.create!(name: "Draft category", category_type: type, published: false)
    @draft_pile = @category.piles.create!(name: "Draft pile", user: users(:two), published: false)
    @draft_card = @pile.cards.create!(head: "Draft card", front: "front", published: false)
    @card_in_draft_pile = @draft_pile.cards.create!(head: "Hidden card", front: "front", published: true)
  end

  test "is served as XML with the sitemap namespace" do
    get "/sitemap.xml"

    assert_response :success
    assert_equal "application/xml", response.media_type
    document = Nokogiri::XML(response.body) { |config| config.strict }
    assert_equal "urlset", document.root.name
    assert_equal "http://www.sitemaps.org/schemas/sitemap/0.9", document.root.namespace.href
  end

  test "lists the home page, categories, piles and cards that guests can read" do
    urls = sitemap_urls

    assert_includes urls, "#{RobotsConfig.site_url}/"
    assert_includes urls, "#{RobotsConfig.site_url}/categories"
    assert_includes urls, "#{RobotsConfig.site_url}#{category_path(@category)}"
    assert_includes urls, "#{RobotsConfig.site_url}#{category_pile_path(@category, @pile)}"
    assert_includes urls, "#{RobotsConfig.site_url}#{category_pile_card_path(@category, @pile, @card)}"
  end

  test "never lists unpublished content or anything inside it" do
    urls = sitemap_urls.join("\n")

    assert_not_includes urls, @draft_category.slug
    assert_not_includes urls, @draft_pile.slug
    assert_not_includes urls, @draft_card.slug
    assert_not_includes urls, @card_in_draft_pile.slug
  end

  test "never lists admin, account or search pages" do
    urls = sitemap_urls.join("\n")

    assert_no_match %r{/admin|/users|/search}, urls
  end

  test "gives each page a last modified time in W3C format" do
    document = Nokogiri::XML(get("/sitemap.xml") && response.body)
    pile_entry = document.remove_namespaces!.xpath("//url[loc[contains(text(), '#{@pile.slug}')]]").first

    assert_equal @pile.updated_at.utc.iso8601, pile_entry.at_xpath("lastmod").text
  end

  test "builds addresses from the configured site, not from the request's Host header" do
    get "/sitemap.xml", headers: { "Host" => "evil.example" }

    assert_response :success
    assert_not_includes response.body, "evil.example"
    assert_includes response.body, RobotsConfig.site_url
  end

  test "can be cached by browsers and proxies for an hour" do
    get "/sitemap.xml"

    assert_includes response.headers["Cache-Control"], "max-age=3600"
    assert_includes response.headers["Cache-Control"], "public"
  end

  test "reuses the cached document instead of rebuilding it" do
    with_memory_cache do
      get "/sitemap.xml"
      first = response.body
      @category.piles.create!(name: "Added later", user: users(:two), published: true)

      get "/sitemap.xml"

      assert_equal first, response.body
    end
  end

  test "a visitor's language does not end up in the cached addresses" do
    with_memory_cache do
      get "/sitemap.xml?locale=da"
      get "/sitemap.xml"

      assert_includes response.body, category_path(@category)
      assert_not_includes response.body, "locale="
    end
  end

  test "stops at the 50,000 URL limit of a single sitemap file" do
    stub_const(SitemapController, :MAX_URLS, 3) do
      assert_equal 3, sitemap_urls.size
    end
  end

  test "robots.txt works with the default settings and points to the sitemap" do
    get "/robots.txt"

    assert_response :success
    assert_includes response.body, "User-agent: *\nAllow: /"
    assert_includes response.body, "Sitemap: #{RobotsConfig.site_url}/sitemap.xml"
  end

  test "there is no static robots.txt or sitemap file hiding the dynamic ones" do
    assert_not Rails.public_path.join("robots.txt").exist?
    assert_not Rails.public_path.join("sitemap.xml").exist?
  end

  private

  def sitemap_urls
    get "/sitemap.xml"
    Nokogiri::XML(response.body).remove_namespaces!.xpath("//url/loc").map(&:text)
  end

  def with_memory_cache
    original = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    yield
  ensure
    Rails.cache = original
  end

  def stub_const(mod, name, value)
    original = mod.const_get(name)
    mod.send(:remove_const, name)
    mod.const_set(name, value)
    yield
  ensure
    mod.send(:remove_const, name)
    mod.const_set(name, original)
  end
end
