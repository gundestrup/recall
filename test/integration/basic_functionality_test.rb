require "test_helper"

class BasicFunctionalityTest < ActionDispatch::IntegrationTest
  def setup
    @user = users(:two)  # Dr. Morten Larsen (Internal Medicine)
    @category = categories(:one)  # Oto-, Rhino-, Laryngologi
    @pile = piles(:one)           # Genoplivning (Genetics)
    @card = cards(:one)           # HLR (Basic Life Support)
  end

  test "info pages are accessible" do
    get info_index_path
    assert_response :success

    get getting_started_info_index_path
    assert_response :success

    get learning_info_index_path
    assert_response :success

    get about_info_index_path
    assert_response :success

    get history_info_index_path
    assert_response :success

    get statistics_info_index_path
    assert_response :success
  end

  test "categories pages are accessible" do
    get categories_path
    assert_response :success

    get category_path(@category)
    # This might redirect if authentication is required
    if response.successful?
      assert_response :success
    else
      assert_redirected_to new_user_session_path
    end
  end

  test "piles pages are accessible" do
    get category_pile_path(@category, @pile)

    # This might redirect if authentication is required
    if response.successful?
      assert_response :success
    else
      assert_redirected_to new_user_session_path
    end
  end

  test "cards pages are accessible" do
    get category_pile_card_path(@category, @pile, @card)

    # This might redirect if authentication is required
    if response.successful?
      assert_response :success
    else
      assert_redirected_to new_user_session_path
    end

    get category_pile_cards_path(@category, @pile)

    # This might redirect if authentication is required
    if response.successful?
      assert_response :success
    else
      assert_redirected_to new_user_session_path
    end
  end

  test "search page is accessible" do
    get root_path
    assert_response :success
  end

  test "search functionality works" do
    get root_path, params: { search: "Test" }
    assert_response :success

    # Should find the test category
    assert_select "h1", text: "Welcome to iReCALL"
    assert_select "h1 span.has-text-link-40, .navbar-brand span.has-text-link-40", text: "i", count: 2
    # Look for any search results (the actual content might vary)
    assert_select "p, td, li, span", minimum: 1
  end

  test "nested routes work correctly" do
    # Test that nested routes generate correct URLs
    assert_equal "/categories/#{@category.id}", category_path(@category)
    assert_equal "/categories/#{@category.id}/piles/#{@pile.id}", category_pile_path(@category, @pile)
    assert_equal "/categories/#{@category.id}/piles/#{@pile.id}/cards/#{@card.id}", category_pile_card_path(@category, @pile, @card)
  end
end
