require "application_system_test_case"

# One user's whole way through the site: make a pile, publish it, add a card, study it and remove the pile again.
class UserWorkflowTest < ApplicationSystemTestCase
  test "a user makes a pile, adds a card, studies it and deletes the pile" do
    user = users(:two)
    category = Category.create!(name: "Workflow Category", category_type: category_types(:one), published: true)
    ui_sign_in(user)

    visit category_path(category)
    click_link "New Pile"
    fill_in "Name", with: "My first pile"
    check "pile[published]"
    find("main form button[type=submit]").click
    assert_selector "h1", text: "My first pile"
    pile = user.piles.find_by!(name: "My first pile")

    visit new_category_pile_card_path(category, pile)
    fill_in "Head", with: "Heart"
    fill_trix 0, "How many chambers?"
    fill_trix 1, "Four"
    check "card[published]"
    click_button "Create Card"
    assert_text "Card was successfully created."

    click_link "Learn"
    assert_text "How many chambers?"

    visit category_pile_path(category, pile)
    accept_confirm { find(".level .buttons").click_button "Delete" }
    assert_text "Pile was successfully destroyed."
    assert_not Pile.exists?(pile.id)
    assert_equal 0, Card.where(pile_id: pile.id).count
  end
end
