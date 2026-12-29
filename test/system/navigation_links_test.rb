require "application_system_test_case"

# Click-through tests for the remaining navigation links: feeds/RSS, the 404 page, the admin
# list page and "Clear" search, Cancel/Back links on forms, the footer language switch.
class NavigationLinksTest < ApplicationSystemTestCase
  setup do
    @admin = users(:one)
    @owner = users(:two)
    @category = Category.create!(name: "Nav Category", category_type: category_types(:one), published: true)
    @pile = @category.piles.create!(name: "Nav Pile", user: @owner, published: true)
    @card = @pile.cards.create!(head: "Nav Card", front: "Nav question", back: "Nav answer", published: true)
  end

  # Chrome shows RSS/XML/JSON as an HTML-escaped viewer or a bare XML document, so read the
  # source and undo the escaping rather than relying on page.text (needs an <html> root).
  def feed_body
    CGI.unescapeHTML(page.source)
  end

  # --- feeds & RSS ----------------------------------------------------------

  test "footer RSS link opens the global RSS feed" do
    visit root_path
    within("footer") { click_link "RSS" }

    assert_current_path feeds_path(format: :rss)
    assert_includes feed_body, "<rss"
  end

  test "feeds page lists the global feed in RSS, JSON and XML" do
    visit feeds_path
    assert_text "Global Feed"

    within(find("section", text: "Global Feed")) { click_link "RSS" }
    assert_current_path feeds_path(format: :rss)
    assert_includes feed_body, "<rss"

    visit feeds_path
    within(find("section", text: "Global Feed")) { click_link "JSON" }
    assert_current_path feeds_path(format: :json)
    assert_includes feed_body, "Latest Piles"

    visit feeds_path
    within(find("section", text: "Global Feed")) { click_link "XML" }
    assert_current_path feeds_path(format: :xml)
    assert_includes feed_body, "Latest Piles"
  end

  test "feeds page links to each category and its RSS, JSON and XML feeds" do
    visit feeds_path
    within(find("tr", text: "Nav Category")) { click_link "Nav Category" }
    assert_current_path category_path(@category)

    {
      "RSS" => [ :rss, "<rss" ],
      "JSON" => [ :json, "Nav Pile" ],
      "XML" => [ :xml, "Nav Pile" ],
    }.each do |label, (format, marker)|
      visit feeds_path
      within(find("tr", text: "Nav Category")) { click_link label }
      assert_current_path category_feeds_path(id: @category.id, format: format)
      assert_includes feed_body, marker, "#{label} feed should contain #{marker}"
    end
  end

  # --- 404 page -------------------------------------------------------------

  test "unknown URLs show the 404 page with working Go home and Search links" do
    visit "/no/such/page"
    assert_text "Error 404"
    assert_text "Page Not Found"

    within(".box") { click_link "Go home" }
    assert_current_path root_path

    visit "/no/such/page"
    within(".box") { click_link "Search" }
    assert_current_path search_index_path
  end

  # --- admin pages ----------------------------------------------------------

  test "admin user management links to each user" do
    quick_sign_in(@admin)
    visit admin_users_path
    assert_text users(:three).email

    click_link users(:three).display_name
    assert_current_path admin_user_path(users(:three))
  end

  test "admin user search can be cleared with the Clear button" do
    quick_sign_in(@admin)
    visit admin_users_path
    assert_no_link "Clear"

    fill_in "search", with: users(:three).email
    click_button "Search"
    assert_text users(:three).email
    assert_no_text users(:two).email
    assert_field "search", with: users(:three).email

    click_link "Clear"
    assert_current_path admin_users_path, ignore_query: true
    assert_field "search", with: ""
    assert_text users(:two).email
    assert_no_link "Clear"
  end

  test "performance page has a Back to Admin link" do
    quick_sign_in(@admin)
    visit admin_yjit_performance_path
    click_link "Back to Admin"
    assert_current_path admin_root_path
  end

  test "admin category list page opens and links to the categories" do
    quick_sign_in(@admin)
    visit categories_path
    assert_text "Nav Category"
    click_link "Nav Category"
    assert_current_path category_path(@category)
  end

  # --- Cancel / Back links --------------------------------------------------

  test "category forms offer a Cancel link back to the category list" do
    quick_sign_in(@admin)
    visit new_category_path
    click_link "Cancel"
    assert_current_path categories_path

    visit edit_category_path(@category)
    click_link "Cancel"
    assert_current_path categories_path
  end

  test "pile edit form Cancel returns to the category" do
    quick_sign_in(@owner)
    visit edit_category_pile_path(@category, @pile)
    click_link "Cancel"
    assert_current_path category_path(@category)
  end

  test "card forms offer a Cancel link back to the pile" do
    quick_sign_in(@owner)
    visit new_category_pile_card_path(@category, @pile)
    click_link "Cancel"
    assert_current_path category_pile_path(@category, @pile)

    visit edit_category_pile_card_path(@category, @pile, @card)
    click_link "Cancel"
    assert_current_path category_pile_path(@category, @pile)
  end

  test "card page Back to pile link and breadcrumbs lead back up" do
    visit category_pile_card_path(@category, @pile, @card)
    click_link "Back to pile"
    assert_current_path category_pile_path(@category, @pile)

    visit category_pile_card_path(@category, @pile, @card)
    within("nav.breadcrumb") { click_link "Nav Category" }
    assert_current_path category_path(@category)

    visit category_pile_card_path(@category, @pile, @card)
    within("nav.breadcrumb") { click_link "Categories" }
    assert_current_path categories_path
  end

  test "learning an empty pile shows a Back to pile link" do
    empty = @category.piles.create!(name: "Empty Pile", user: @owner, published: true)
    visit learn_category_pile_path(@category, empty)
    assert_text "no published cards"

    click_link "Back to pile"
    assert_current_path category_pile_path(@category, empty)
  end

  test "license page links to and from the About page" do
    visit about_info_index_path
    click_link "Read the GNU Affero General Public License v3.0"
    assert_current_path license_info_index_path

    click_link "Back to About"
    assert_current_path about_info_index_path
  end

  test "footer links open About and History" do
    visit root_path
    within("footer") { click_link "About" }
    assert_current_path about_info_index_path

    within("footer") { click_link "History" }
    assert_current_path history_info_index_path
  end

  # --- language switch ------------------------------------------------------

  test "footer language dropdown shows the current language and switches to the other" do
    visit about_info_index_path
    button = find("footer button.language-switch-button")
    assert_includes button.text, "English"
    assert_selector "footer button.language-switch-button img.language-flag", visible: :all
    assert_equal "false", button["aria-expanded"]
    assert_selector "footer .dropdown-menu a", visible: :hidden, count: 1

    button.click
    assert_selector "footer .dropdown.is-active"
    assert_equal "true", find("footer button.language-switch-button")["aria-expanded"]
    within("footer .dropdown-menu") { click_link "Dansk" }

    assert_selector "html[lang=da]"
    assert_selector "footer button.language-switch-button", text: "Dansk"
    find("footer button.language-switch-button").click
    assert_selector "footer .dropdown-menu a[hreflang=en]", text: "English"
  end

  test "language dropdown closes when clicking elsewhere" do
    visit root_path
    find("footer button.language-switch-button").click
    assert_selector "footer .dropdown.is-active"

    find("h1, .title", match: :first).click
    assert_no_selector "footer .dropdown.is-active"
  end
end
