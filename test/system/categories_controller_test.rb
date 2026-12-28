require "application_system_test_case"

# The category pages, and an admin creating, changing and deleting a category through the forms.
class CategoriesSystemTest < ApplicationSystemTestCase
  setup do
    @admin = users(:one)
    @category = Category.create!(name: "Test Category", category_type: category_types(:one), published: true)
  end

  test "can visit categories index page" do
    visit categories_path
    assert_text "Categories"
    assert_text @category.name
  end

  test "the category page shows its published piles" do
    @category.piles.create!(name: "Open Pile", user: users(:two), published: true)
    @category.piles.create!(name: "Draft Pile", user: users(:two), published: false)

    visit category_path(@category)

    assert_selector "h1", text: "Test Category"
    assert_link "Open Pile"
    assert_no_text "Draft Pile"
  end

  test "an admin creates a category and edits it" do
    quick_sign_in(@admin)
    visit categories_path
    click_link "New Category"
    assert_current_path new_category_path
    fill_in "Name", with: "Clicked Category"
    select category_types(:one).name, from: "category[category_type_id]"
    find("main form.box button[type=submit]").click

    assert_text "Clicked Category"
    category = Category.find_by!(name: "Clicked Category")
    assert_equal category_types(:one), category.category_type

    visit edit_category_path(category)
    fill_in "Name", with: "Renamed Category"
    find("main form.box button[type=submit]").click

    assert_text "Renamed Category"
    assert_equal "Renamed Category", category.reload.name
  end

  test "an admin deletes a category after confirming" do
    quick_sign_in(@admin)
    visit categories_path(search: "")
    row = "tr##{ActionView::RecordIdentifier.dom_id(@category)}"

    accept_confirm { find("#{row} button[aria-label='Delete']").click }

    assert_no_selector row
    assert_not Category.exists?(@category.id)
  end

  test "a regular user gets no controls and is turned away from the form" do
    quick_sign_in(users(:two))
    visit categories_path
    assert_text "Test Category"
    assert_no_link "New Category"
    assert_no_selector "button[aria-label='Delete']"

    visit edit_category_path(@category)
    assert_text "You are not authorized"
    assert_current_path root_path
  end

  test "can search categories" do
    Category.create!(name: "Searchable Category", category_type: category_types(:one), published: true)

    visit categories_path
    fill_in "search", with: "Searchable"
    click_button "Search"

    assert_text "Searchable Category"
    assert_no_link "Test Category"
  end
end
