require "application_system_test_case"

# Test suite for InfoController functionality
# Tests all info pages (index, getting_started, learning, about, history, statistics)
class InfoSystemTest < ApplicationSystemTestCase
  test "can visit info index page" do
    visit "/info"
    assert_text "Most Popular Piles"
    assert_text "Newest Piles"
  end

  test "can visit getting started page" do
    visit "/info/getting_started"
    assert_text "Getting Started"
  end

  test "can visit learning page" do
    visit "/info/learning"
    assert_text "How learning works"
  end

  test "the old help address and the contents lead to the right part of getting started" do
    visit "/info/help"
    assert_text "Icons & Features"
    assert_current_path %r{/info/getting_started#icons-and-features\z}, url: true

    click_link "Publication"
    assert_current_path(/#publication\z/, url: true)
    assert_operator page.evaluate_script("document.getElementById('publication').getBoundingClientRect().top"), :<, page.evaluate_script("window.innerHeight")
  end

  test "can visit about page" do
    visit "/info/about"
    assert_text "About"
  end

  test "can visit history page" do
    visit "/info/history"
    assert_text "History"
  end

  test "can visit statistics page" do
    visit "/info/statistics"
    assert_text "Overview"
    assert_text "Categories"
    assert_text "Piles"
    assert_text "Cards"
    assert_text "Users"
  end

  test "statistics page shows data" do
    # Create some test data
    category = Category.create!(name: "Test Category", category_type: category_types(:one))
    pile = category.piles.create!(name: "Test Pile", user: create_user)
    pile.cards.create!(head: "Question", front: "Question", back: "Answer")

    visit "/info/statistics"

    assert_text "1"  # Categories count
    assert_text "1"  # Piles count
    assert_text "1"  # Cards count
  end

  private

  def create_user
    users(:one)
  end
end
