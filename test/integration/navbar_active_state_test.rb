require "test_helper"

class NavbarActiveStateTest < ActionDispatch::IntegrationTest
  setup do
    @category = categories(:one)
    @pile = piles(:four)
    @card = cards(:four)
  end

  test "marks the current page in the navbar" do
    get root_path
    assert_active_nav "iReCALL"

    get search_index_path
    assert_active_nav "Search"

    get categories_path
    assert_active_nav "Categories"

    get getting_started_info_index_path
    assert_active_nav "Getting started"

    get statistics_info_index_path
    assert_active_nav "Statistics"

    get learning_info_index_path
    assert_active_nav "Learning"
  end

  test "keeps Categories active on nested category pages" do
    [
      category_path(@category),
      category_piles_path(@category),
      category_pile_path(@category, @pile),
      category_pile_cards_path(@category, @pile),
      category_pile_card_path(@category, @pile, @card),
      learn_category_pile_path(@category, @pile),
      practice_category_path(@category),
    ].each do |path|
      get path
      assert_response :success, path
      assert_active_nav "Categories", path
    end
  end

  test "leaves the navbar without an active item on pages that are not in it" do
    get about_info_index_path
    assert_select "nav.navbar a.navbar-item.is-active", count: 0
    assert_select "nav.navbar a.navbar-item[aria-current]", count: 0
  end

  test "admin link is active across admin pages" do
    sign_in_as(users(:one))

    get admin_root_path
    assert_active_nav "Admin"

    get admin_users_path
    assert_active_nav "Admin"
  end

  test "account link is active on the account page" do
    user = users(:two)
    sign_in_as(user)

    get user_path(user)
    assert_active_nav user.display_name

    get edit_user_registration_path
    assert_active_nav user.display_name
  end

  test "navbar link titles do not repeat the link text" do
    sign_in_as(users(:one))
    get root_path

    css_select("nav.navbar a.navbar-item[title]").each do |link|
      assert_not_equal link.text.squish, link["title"]
    end
  end

  test "active state survives an explicit locale parameter" do
    get categories_path(locale: "da")
    assert_active_nav "Kategorier"
  end

  private

  def sign_in_as(user)
    post user_session_path, params: { user: { email: user.email, password: "password1234" } }
  end

  def assert_active_nav(text, message = nil)
    assert_select "nav.navbar a.navbar-item.is-active[aria-current='page']",
      { count: 1, text: text }, message
  end
end
