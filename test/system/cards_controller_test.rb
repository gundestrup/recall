require "application_system_test_case"

# The pages of one card and the card list of a pile, as a guest and as the owner. Creating, editing, deleting and
# searching cards through the forms is in card_workflow_test.rb.
class CardsSystemTest < ApplicationSystemTestCase
  setup do
    @owner = users(:two)
    @category = Category.create!(name: "Test Category", category_type: category_types(:one), published: true)
    @pile = @category.piles.create!(name: "Test Pile", user: @owner, published: true)
    @card = @pile.cards.create!(head: "Test Card", front: "Test Question", back: "Test Answer", note: "Textbook p. 12", published: true)
    @draft = @pile.cards.create!(head: "Draft Card", front: "Draft Question", back: "Draft Answer", published: false)
  end

  test "a guest sees the published cards of a pile and no way to add one" do
    visit category_pile_cards_path(@category, @pile)

    assert_link "Test Card"
    assert_no_text "Draft Card"
    assert_no_link "New Card"
  end

  test "the owner also sees drafts and can add a card" do
    quick_sign_in(@owner)
    visit category_pile_cards_path(@category, @pile)

    assert_link "Test Card"
    assert_link "Draft Card"
    assert_link "New Card"
  end

  test "the card page shows both sides and the note, and leads back to the pile" do
    visit category_pile_cards_path(@category, @pile)
    click_link "Test Card"

    assert_current_path category_pile_card_path(@category, @pile, @card)
    assert_text "Test Question"
    assert_text "Test Answer"
    assert_text "Textbook p. 12"

    find(".card-footer a", match: :first).click
    assert_current_path category_pile_path(@category, @pile)
    assert_selector "h1", text: "Test Pile"
  end

  test "a guest is sent to the sign-in page instead of the card form" do
    [ new_category_pile_card_path(@category, @pile), edit_category_pile_card_path(@category, @pile, @card) ].each do |path|
      visit path
      assert_current_path new_user_session_path
      assert_no_selector "trix-editor"
    end
  end
end
