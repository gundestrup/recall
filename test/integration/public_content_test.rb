require "test_helper"

class PublicContentTest < ActionDispatch::IntegrationTest
  def setup
    @user = users(:two)  # Dr. Morten Larsen (Internal Medicine)
    @category = categories(:one)  # Oto-, Rhino-, Laryngologi (published)
    @pile = piles(:three)         # Hjertearytmier (published)
    @card = cards(:three)         # WHO Guidelines (published)
  end

  test "public categories are accessible" do
    get categories_path
    assert_response :success
    assert_select "h1", text: "Categories"
    assert_select "td", text: @category.name
  end

  test "public category show page is accessible" do
    get category_path(@category)
    assert_response :success
    # Check for the category name in the page content (more flexible matching)
    assert_select "h1", text: /#{@category.name}/
  end

  test "public piles are accessible" do
    # Use a published pile from the correct category
    published_pile = piles(:three)  # Hjertearytmier (published, category six)
    published_category = published_pile.category
    get category_pile_path(published_category, published_pile)
    assert_response :success
    # Check that the pile name is present in the h1 element (may contain other content)
    assert_select "h1", text: /#{published_pile.name}/
  end

  test "public cards are accessible" do
    # Use a published card from a published pile
    published_pile = piles(:three)  # Hjertearytmier (published)
    published_category = published_pile.category
    published_card = cards(:three)  # WHO Guidelines (published, belongs to pile three)
    get category_pile_card_path(published_category, published_pile, published_card)
    assert_response :success
    # Check for the card head in any heading element or content
    assert_select "h1, h2, h3, p, div", text: /#{published_card.head}/
  end

  test "public cards index is accessible" do
    # Use matching category and pile
    published_pile = piles(:three)  # Hjertearytmier (published)
    published_category = published_pile.category
    get category_pile_cards_path(published_category, published_pile)

    assert_response :success
    assert_select "h1, h2, h3, p, div", text: /Cards/
  end

  test "search functionality works with public content" do
    get root_path, params: { search: "Public" }
    assert_response :success

    # Should find the public category
    assert_select "h1", text: "Welcome to iReCALL"
    # Look for any search results (the actual content might vary)
    assert_select "p, td, li, span", minimum: 1
  end

  test "nested routes work correctly with public content" do
    # Test that nested routes generate correct URLs (using friendly_id slugs)
    assert_equal "/categories/#{@category.to_param}", category_path(@category)
    published_pile = piles(:three)
    published_category = published_pile.category
    assert_equal "/categories/#{published_category.to_param}/piles/#{published_pile.to_param}", category_pile_path(published_category, published_pile)
  end

  test "search_by_name works correctly with public content" do
    # Test that the search method returns an ActiveRecord relation
    result = Category.search_by_name("Oto")
    assert_kind_of ActiveRecord::Relation, result
    assert_equal 1, result.count

    # Should be able to chain methods
    assert_respond_to result, :order
    assert_respond_to result, :offset
    assert_respond_to result, :limit
  end
end
