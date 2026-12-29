require "test_helper"

class SearchControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:one)
    @category = categories(:one)
    @pile = piles(:one)
    @public_pile = piles(:three)
    @card = cards(:one)
    @public_card = cards(:three)
  end

  test "search page renders its form and heading" do
    get search_index_path

    assert_response :success
    assert_select "h1", text: "Search"
    assert_select "h1 svg.lucide-search"
    assert_select "form[action='#{search_index_path}'][method='get']" do
      assert_select "input[name='search']"
      assert_select "button[type='submit']"
    end
  end

  test "a search from the page answers with the results only" do
    get search_index_path(search: @public_pile.name), headers: { "Turbo-Frame" => "search_results" }

    assert_response :success
    assert_select "turbo-frame#search_results[target='_top'] tr.search-result.pile"
    assert_select "nav", count: 0
  end

  test "a search without text shows the categories and no message about results" do
    [ {}, { search: "" }, { search: "  " } ].each do |params|
      get search_index_path, params: params
      assert_select ".notification", { count: 0 }, params.inspect
      assert_select "h4[data-live-search-target=summary]", { text: "Browse Categories" }, params.inspect
    end
    assert_select ".browse-category-grid .cell .box.browse-category-card", minimum: 1
    assert_select ".browse-category-card svg.lucide-tags", minimum: 1
    assert_select ".browse-category-card .count-tag svg.lucide-layers", minimum: 1
    assert_select ".browse-category-card .count-tag[title*='pile']", minimum: 1
  end

  test "a search without hits offers the same categories, whichever page it starts from" do
    [ search_index_path(search: "zzzqqq"), categories_path(search: "zzzqqq") ].each do |path|
      get path
      assert_select "h3", text: "No results found"
      assert_select ".browse-category-card", { minimum: 1 }, path
    end
  end

  test "a long result list is cut off and says so" do
    pile = piles(:four)
    (SearchService::RESULT_LIMIT + 1).times { |number| pile.cards.create!(head: "Wombat #{number}", front: "Q", published: true) }

    get search_index_path(search: "Wombat")

    assert_select "h2", text: /#{SearchService::RESULT_LIMIT + 1} results/
    assert_select "p", text: /Only the first #{SearchService::RESULT_LIMIT} of each kind are shown/
    assert_select "a", text: /\AWombat \d+\z/, count: SearchService::RESULT_LIMIT
  end

  test "search page is translated to Danish" do
    get search_index_path(locale: "da", search: "zzzqqq")

    assert_response :success
    assert_select "h1", text: "Søg"
    assert_select "h3", text: "Ingen resultater fundet"
    assert_select "h4", text: "Gennemse kategorier"
    assert_select ".browse-category-card .count-tag[title*='bunker']", minimum: 1
  end

  test "search results are translated to Danish" do
    get search_index_path(locale: "da"), params: { search: @category.name }

    assert_response :success
    assert_select "th", text: "Navn"
    assert_select "th", text: "Placering"
    assert_select "tr.search-result.category .tag", text: "Kategori"
  end

  test "search returns a matching category row" do
    get search_index_path, params: { search: @category.name }

    assert_response :success
    assert_select "tr.search-result.category" do
      assert_select "a[href='#{category_path(@category)}']", text: @category.name
    end
    assert_select "h3", text: "No results found", count: 0
  end

  test "search returns a matching pile row" do
    get search_index_path, params: { search: @public_pile.name }

    assert_response :success
    assert_select "tr.search-result.pile" do
      assert_select "a[href='#{category_pile_path(@public_pile.category, @public_pile)}']", text: @public_pile.name
    end
  end

  test "search returns a matching card row" do
    get search_index_path, params: { search: @public_card.head }

    assert_response :success
    assert_select "tr.search-result.card" do
      assert_select "a[href='#{category_pile_card_path(@public_card.pile.category, @public_card.pile, @public_card)}']"
    end
  end

  test "search hides unpublished content from guests" do
    get search_index_path, params: { search: @pile.name }

    assert_response :success
    assert_select "tr.search-result.pile", count: 0
  end

  test "search shows a user's own unpublished content" do
    sign_in @user
    get search_index_path, params: { search: @pile.name }

    assert_response :success
    assert_select "tr.search-result.pile" do
      assert_select "a", text: @pile.name
    end
  end

  test "search passes pagination and sorting to the results" do
    get search_index_path, params: { search: @category.name, page: 2, sort: "name" }

    assert_response :success
    assert_select "form input[name='search'][value=?]", @category.name
  end

  test "search handles special characters and long queries" do
    get search_index_path, params: { search: "#{@category.name}' \"quoted\" #{'a' * 500}" }

    assert_response :success
  end

  test "search across models reports an empty result for an unknown query" do
    get search_index_path, params: { search: "nonexistent_query_xyz" }

    assert_response :success
    assert_includes response.body, "No results found"
    assert_includes response.body, "Browse Categories"
  end
end
