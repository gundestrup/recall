require "application_system_test_case"

# Test suite for PilesController functionality
# Tests CRUD operations, search, learning mode, and nested navigation
class PilesSystemTest < ApplicationSystemTestCase
  def setup
    @user = users(:two)  # Use fixture user
    @category = Category.create!(name: "Test Category", category_type: category_types(:one), published: true)
    @pile = @category.piles.create!(name: "Test Pile", user: @user, published: true)
  end

  test "can visit piles index page" do
    visit categories_path
    click_on @category.name
    assert_text "Test Category"
    assert_text @pile.name
    assert_selector "h1 svg.lucide-tags"
    assert_selector "tr#pile_#{@pile.id} svg.lucide-layers"
    assert_icon_matches_text("h1 svg.lucide-tags", "h1 span:last-child")
    assert_icon_matches_text(".count-tag svg", ".count-tag")
  end

  test "the pile page shows its description and cards, and links to the card list" do
    @pile.update!(description: "What this pile is about")
    @pile.cards.create!(head: "First card", front: "Question", back: "Answer", published: true)

    visit category_pile_path(@category, @pile)
    assert_selector "h1", text: "Test Pile"
    assert_text "What this pile is about"
    click_link "First card"

    assert_selector "h1", text: "First card"
  end

  test "an unpublished pile is only shown to its owner" do
    @pile.update!(published: false)

    visit category_pile_path(@category, @pile)
    assert_current_path new_user_session_path
    assert_no_text "Test Pile"

    quick_sign_in(@user)
    visit category_pile_path(@category, @pile)
    assert_selector "h1", text: "Test Pile"
  end

  test "can learn pile" do
    @pile.cards.create!(head: "Heart", front: "How many chambers?", back: "Four chambers", published: true)

    visit category_pile_path(@category, @pile)
    assert_difference -> { @pile.reload.popularity }, 1 do
      click_on "Learn"
      assert_current_path learn_category_pile_path(@category, @pile)
      assert_text "How many chambers?"
    end
  end

  test "resting the pointer on Learn does not count as a use" do
    visit category_pile_path(@category, @pile)
    assert_no_difference -> { @pile.reload.popularity } do
      find("a[href='#{learn_category_pile_path(@category, @pile)}']").hover
      sleep 0.5 # Turbo waits 100 ms before it fetches a link.
    end
  end

  private

  def assert_icon_matches_text(icon_selector, text_selector)
    icon_height = evaluate_script("document.querySelector(arguments[0]).getBoundingClientRect().height", icon_selector)
    text_font_size = evaluate_script("parseFloat(getComputedStyle(document.querySelector(arguments[0])).fontSize)", text_selector)

    assert_in_delta text_font_size, icon_height, 1.0,
      "#{icon_selector} should match the text size of #{text_selector}"
  end
end
