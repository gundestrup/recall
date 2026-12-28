require "application_system_test_case"

# Click-through tests for the card lifecycle and the pile page buttons.
class CardWorkflowTest < ApplicationSystemTestCase
  setup do
    @owner = users(:two)
    @other = users(:three)
    @category = Category.create!(name: "Workflow Category", category_type: category_types(:one), published: true)
    @pile = @category.piles.create!(name: "Workflow Pile", user: @owner, published: true)
    @card = @pile.cards.create!(head: "Existing Card", front: "Existing question", back: "Existing answer", published: true)
  end

  test "owner creates a card from the pile through the form" do
    quick_sign_in(@owner)
    visit category_pile_path(@category, @pile)
    click_link "Learn"
    assert_text "Existing Card"

    visit category_pile_cards_path(@category, @pile)
    click_link "New Card"
    assert_field "Head", wait: 15
    fill_in "Head", with: "Brand new card"
    fill_trix 0, "What is typed in the front?"
    fill_trix 1, "The back text"
    fill_in "Reference note", with: "Textbook p. 12"
    click_button "Create Card"

    assert_text "Card was successfully created."
    card = @pile.cards.find_by!(head: "Brand new card")
    assert_includes card.front.to_plain_text, "What is typed in the front?"
    assert_includes card.back.to_plain_text, "The back text"
    assert_equal "Textbook p. 12", card.note
  end

  test "form shows an error and keeps the page when the head is missing" do
    quick_sign_in(@owner)
    visit new_category_pile_card_path(@category, @pile)
    page.execute_script("document.querySelector('form.box').noValidate = true")
    click_button "Create Card"
    assert_text(/prevented this card from being saved|can't be blank/i)
    assert_equal 1, @pile.cards.count
  end

  test "owner edits a card and the change shows on the card page" do
    quick_sign_in(@owner)
    visit category_pile_card_path(@category, @pile, @card)
    click_link "Edit"
    assert_selector "trix-editor", count: 2, wait: 15 # The form has replaced the card page.
    fill_in "Head", with: "Renamed card"
    click_button "Update Card"

    assert_text "Renamed card"
    assert_equal "Renamed card", @card.reload.head
  end

  test "owner deletes a card after confirming" do
    quick_sign_in(@owner)
    visit category_pile_card_path(@category, @pile, @card)
    accept_confirm { click_button "Delete" }

    assert_no_text "Existing Card"
    assert_not Card.exists?(@card.id)
  end

  test "dismissing the delete confirmation keeps the card" do
    quick_sign_in(@owner)
    visit category_pile_card_path(@category, @pile, @card)
    dismiss_confirm { click_button "Delete" }

    assert_text "Existing Card"
    assert Card.exists?(@card.id)
  end

  test "owner sees edit and delete on their pile and can open the edit form" do
    quick_sign_in(@owner)
    visit category_pile_path(@category, @pile)
    assert_link "Edit pile"
    assert_selector ".level .buttons button", text: "Delete"

    click_link "Edit pile"
    assert_current_path edit_category_pile_path(@category, @pile)
    fill_in "Name", with: "Renamed pile"
    find("main form button[type=submit]").click
    assert_text "Renamed pile"
    assert_equal "Renamed pile", @pile.reload.name
  end

  test "owner deletes a pile after confirming" do
    quick_sign_in(@owner)
    visit category_pile_path(@category, @pile)
    accept_confirm { find(".level .buttons").click_button "Delete" }

    assert_no_selector "h1", text: "Workflow Pile"
    assert_not Pile.exists?(@pile.id)
  end

  test "another user and guests get no edit or delete controls" do
    visit category_pile_card_path(@category, @pile, @card)
    assert_no_link "Edit"
    assert_no_link "Delete"
    assert_no_button "Delete"

    quick_sign_in(@other)
    visit category_pile_card_path(@category, @pile, @card)
    assert_text "Existing Card"
    assert_no_link "Edit"
    assert_no_link "Delete"
    assert_no_button "Delete"
  end

  test "export buttons link to the CSV, JSON and XML downloads" do
    visit category_pile_path(@category, @pile)
    assert_link "CSV", href: /csv_export.*\.csv/
    assert_link "JSON", href: /json_export.*\.json/
    assert_link "XML", href: /xml_export.*\.xml/
  end

  test "card list search filters the cards" do
    @pile.cards.create!(head: "Zebra stripes", front: "Zebra question", back: "Zebra answer", published: true)
    quick_sign_in(@owner)
    visit category_pile_cards_path(@category, @pile)
    fill_in "search", with: "Zebra"
    click_button "Search"

    assert_text "Zebra stripes"
    assert_no_text "Existing Card"
  end

  test "category page lists the pile and links to it" do
    visit category_path(@category)
    click_link "Workflow Pile"
    assert_current_path category_pile_path(@category, @pile)
  end
end
