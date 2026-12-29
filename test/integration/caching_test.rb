require "test_helper"

# Covers the three kinds of caching: HTTP headers for guests, fragment caching of list rows,
# and the cached statistics. The suite's cache store discards everything, so these tests swap
# in a memory store and switch caching on for their duration.
class CachingTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @store = ActiveSupport::Cache::MemoryStore.new
    @previous = [ Rails.cache, ActionController::Base.cache_store, ActionController::Base.perform_caching,
                  ActionController::Base.allow_forgery_protection ]
    # The suite turns forgery protection off; the token checks below need it on.
    ActionController::Base.allow_forgery_protection = true
    Rails.cache = @store
    ActionController::Base.cache_store = @store
    ActionController::Base.perform_caching = true

    @user = users(:two)
    @category = Category.create!(name: "Cache Category", category_type: category_types(:one), published: true)
    @pile = @category.piles.create!(name: "Cache Pile", user: @user, published: true)
    @card = @pile.cards.create!(head: "Cache Card", front: "Q", back: "A", published: true)
    @private_pile = @category.piles.create!(name: "Hidden Pile", user: @user, published: false)
  end

  teardown do
    Rails.cache, ActionController::Base.cache_store, ActionController::Base.perform_caching,
      ActionController::Base.allow_forgery_protection = @previous
  end

  # HTTP caching for guests

  test "public pages are shareable for a guest and carry no session cookie or token" do
    [ root_path, categories_path, category_path(@category), category_pile_path(@category, @pile),
      category_pile_cards_path(@category, @pile), category_pile_card_path(@category, @pile, @card),
      statistics_info_index_path ].each do |path|
      get path
      assert_response :success, path
      assert_includes response.headers["Cache-Control"], "public", path
      assert_includes response.headers["Cache-Control"], "s-maxage=60", path
      assert_equal "60", response.headers["X-Accel-Expires"], path
      assert_nil response.headers["Set-Cookie"], "#{path} must not set a session cookie"
      assert_select "meta[name=csrf-token]", count: 0
    end
  end

  test "browsers must revalidate, so a visitor who signs in never sees the signed-out page" do
    get category_path(@category)
    assert_includes response.headers["Cache-Control"], "max-age=0"
  end

  test "a shared cache keeps the guest page away from requests that carry a cookie" do
    [ category_path(@category), feeds_path, feeds_path(format: :rss) ].each do |path|
      get path
      assert_includes response.headers["Vary"].split(/,\s*/), "Cookie", path
    end
  end

  test "a signed-in user gets a private page with a token and a session" do
    sign_in @user
    get category_path(@category)
    assert_response :success
    assert_not_includes response.headers["Cache-Control"].to_s, "public"
    assert_select "meta[name=csrf-token]"
  end

  test "a request that already has a session cookie stays private" do
    cookies[Rails.application.config.session_options[:key]] = "existing-session"
    get category_path(@category)
    assert_not_includes response.headers["Cache-Control"].to_s, "public"
  end

  test "search results are never shared" do
    get categories_path(search: "Cache")
    assert_not_includes response.headers["Cache-Control"].to_s, "public"
  end

  test "a guest asking for an unpublished pile is redirected, with a flash and without shared caching" do
    get category_pile_path(@category, @private_pile)
    assert_response :redirect
    assert_not_includes response.headers["Cache-Control"].to_s, "public"
    assert_nil response.headers["X-Accel-Expires"]
    follow_redirect!
    assert_select ".notification", text: /not authorized|sign in|log in/i
  end

  test "a missing record is not cached" do
    get category_pile_path(@category, "no-such-pile")
    assert_response :not_found
    assert_not_includes response.headers["Cache-Control"].to_s, "public"
  end

  test "pages that change data or depend on a session are not shared" do
    get new_user_session_path
    assert_not_includes response.headers["Cache-Control"].to_s, "public"
  end

  # Fragment caching

  test "list rows are cached and reused" do
    get category_pile_cards_path(@category, @pile)
    assert_select "tr##{ActionView::RecordIdentifier.dom_id(@card)}"
    keys = @store.instance_variable_get(:@data).keys
    assert keys.any? { |key| key.include?("card-row") || key.include?("views/") }, "expected a fragment, got #{keys.inspect}"
  end

  test "links in a cached row follow the visitor's own choice of language" do
    get categories_path(locale: "da")
    assert_select "tr##{ActionView::RecordIdentifier.dom_id(@category)} a[href='#{category_path(@category, locale: "da")}']"

    get categories_path, headers: { "Accept-Language" => "da" }
    assert_select "tr##{ActionView::RecordIdentifier.dom_id(@category)} a[href='#{category_path(@category)}']"
  end

  test "a cached row holds no token, because it is shared between users" do
    sign_in @user
    get category_path(@category)

    row = "tr##{ActionView::RecordIdentifier.dom_id(@pile)}"
    assert_select "#{row} form"
    assert_select "#{row} input[name=authenticity_token]", count: 0
  end

  test "a card row is rebuilt after the card changes" do
    get category_pile_cards_path(@category, @pile)
    assert_select "td", text: "Cache Card"

    @card.update!(head: "Renamed Card")
    get category_pile_cards_path(@category, @pile)
    assert_select "td a", text: "Renamed Card"
    assert_select "td a", text: "Cache Card", count: 0
  end

  test "a pile row shows a new card count straight away although counters do not touch updated_at" do
    get category_path(@category)
    assert_select "tr##{ActionView::RecordIdentifier.dom_id(@pile)} .tag", text: "1 card"

    @pile.cards.create!(head: "Second", front: "Q2", back: "A2", published: true)
    get category_path(@category)
    assert_select "tr##{ActionView::RecordIdentifier.dom_id(@pile)} .tag", text: "2 cards"
  end

  test "a category row shows new counters" do
    get categories_path
    assert_select "tr##{ActionView::RecordIdentifier.dom_id(@category)}", text: /2 piles/

    @category.piles.create!(name: "Another", user: @user, published: true)
    get categories_path
    assert_select "tr##{ActionView::RecordIdentifier.dom_id(@category)}", text: /3 piles/
  end

  test "a row cached for a guest has no edit buttons and the owner's row does" do
    get category_pile_cards_path(@category, @pile)
    assert_select "a[aria-label=Edit]", count: 0

    sign_in @user
    get category_pile_cards_path(@category, @pile)
    assert_select "a[aria-label=Edit]", minimum: 1
  end

  # Low-level caching

  test "front page statistics are reused until they expire" do
    first = ApplicationRecord.frontpage_statistics
    @category.piles.create!(name: "Brand new pile", user: @user, published: true)

    assert_equal first[:recent_piles].map(&:id), ApplicationRecord.frontpage_statistics[:recent_piles].map(&:id)

    travel(StatisticsConcern::STATISTICS_TTL + 1.second) do
      assert_includes ApplicationRecord.frontpage_statistics[:recent_piles].map(&:name), "Brand new pile"
    end
  end

  test "statistics can be expired on demand" do
    ApplicationRecord.frontpage_statistics
    created = @category.piles.create!(name: "Expire me", user: @user, published: true)
    ApplicationRecord.expire_statistics_cache
    assert_includes ApplicationRecord.frontpage_statistics[:recent_piles].map(&:id), created.id
  end

  test "statistics hold plain records, not relations" do
    stats = ApplicationRecord.detailed_statistics
    assert_kind_of Array, stats[:popular_piles]
    assert_kind_of Integer, stats[:total_cards]
  end

  test "nothing is cached while caching is off" do
    ActionController::Base.perform_caching = false
    ApplicationRecord.frontpage_statistics
    assert_nil @store.read("statistics/frontpage")
  end

  test "the home and statistics pages run no queries once the statistics are cached" do
    [ root_path, statistics_info_index_path ].each do |path|
      get path
      assert_response :success
      queries = capture_queries { get path }

      assert_select "a[href='#{category_pile_path(@category, @pile)}']"
      assert_empty queries, path
    end
  end

  private

  def capture_queries
    queries = []
    count = ->(event) { queries << event.payload[:sql] unless event.payload[:name] == "SCHEMA" }
    ActiveSupport::Notifications.subscribed(count, "sql.active_record") { yield }
    queries
  end
end
