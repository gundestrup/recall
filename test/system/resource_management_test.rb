require "application_system_test_case"

# Click-through tests for pile and card management: creating piles and cards through the
# forms, the inline "add card" panel, what other users may and may not do, and cascade
# deletion. (Edit/delete of a single card or pile by its owner is in card_workflow_test.rb.)
class ResourceManagementTest < ApplicationSystemTestCase
  setup do
    @owner = users(:two)
    @other = users(:three)
    @category = Category.create!(name: "Test Category", category_type: category_types(:one), published: true)
    @pile = @category.piles.create!(name: "Test Pile", user: @owner, published: true)
    @card = @pile.cards.create!(head: "Test Card", front: "Test Question", back: "Test Answer", published: true)
  end

  # A click can occasionally be lost while a freshly loaded page settles. A lost click shows
  # no dialog and sends no request, so retrying it is safe.
  def click_confirming(accept:, tries: 3)
    attempts = 0
    begin
      send(accept ? :accept_confirm : :dismiss_confirm, wait: 3) { yield }
    rescue Capybara::ModalNotFound
      attempts += 1
      retry if attempts < tries
      raise
    end
  end

  # A real mouse click right after a page load can be lost when the machine is busy; a DOM
  # click goes through the same form-submit handling without that race.
  def dom_click_button(label)
    page.execute_script("arguments[0].click()", find_button(label))
  end

  # Sends a same-origin request with the page's CSRF token, the way a hand-crafted request
  # from a signed-in browser would. Returns the HTTP status (0 for an opaque redirect).
  def send_request(method, path, body: nil)
    evaluate_async_script(<<~JS, method, path, body)
      const done = arguments[arguments.length - 1];
      const [method, path, body] = arguments;
      const meta = document.querySelector("meta[name='csrf-token']");
      const field = document.querySelector("input[name='authenticity_token']");
      const token = meta ? meta.content : (field ? field.value : "");
      fetch(path, {
        method: method, credentials: "same-origin", redirect: "manual",
        headers: { "X-CSRF-Token": token, "Content-Type": "application/x-www-form-urlencoded" },
        body: body
      }).then(r => done(r.status)).catch(() => done(-1));
    JS
  end

  # --- pile: create -------------------------------------------------------

  test "user creates a pile from the category page and becomes its owner" do
    quick_sign_in(@owner)
    visit category_path(@category)
    click_link "New Pile"
    assert_current_path new_category_pile_path(@category)

    fill_in "Name", with: "Freshly Made Pile"
    fill_in "Description", with: "Made through the form"
    check "Published"
    dom_click_button "Create Pile"

    assert_text "Pile was successfully created."
    assert_text "Freshly Made Pile"
    pile = @category.piles.find_by!(name: "Freshly Made Pile")
    assert_equal @owner, pile.user
    assert pile.published?
    assert_equal "Made through the form", pile.description
  end

  test "a pile created by another user belongs to that user, not the category's other owners" do
    quick_sign_in(@other)
    visit new_category_pile_path(@category)
    fill_in "Name", with: "Other's Pile"
    dom_click_button "Create Pile"

    assert_text "Pile was successfully created."
    assert_equal @other, @category.piles.find_by!(name: "Other's Pile").user
    assert_equal @owner, @pile.reload.user
  end

  test "creating a pile without a name shows the error and Cancel returns to the category" do
    quick_sign_in(@owner)
    visit new_category_pile_path(@category)
    page.execute_script("document.querySelector('form.box').noValidate = true")
    dom_click_button "Create Pile"

    assert_text(/prevented this pile from being saved/i)
    assert_equal 1, @category.piles.count

    click_link "Cancel"
    assert_current_path category_path(@category)
  end

  # --- cards: inline "add card" panel --------------------------------------

  test "owner adds a card with the inline panel and it appears in the list" do
    quick_sign_in(@owner)
    visit category_pile_path(@category, @pile)

    click_link "Add new card to this pile"
    assert_text "Add New Card"
    fill_in "Head", with: "Inline Card"
    fill_trix 0, "Inline question"
    fill_trix 1, "Inline answer"
    fill_in "Notes", with: "Inline note"
    click_button "Save card"

    assert_selector "[id$=cards-list]", text: "Inline Card"
    assert_link "Add new card to this pile" # panel closed again
    card = @pile.cards.find_by!(head: "Inline Card")
    assert_includes card.front.to_plain_text, "Inline question"
    assert_includes card.back.to_plain_text, "Inline answer"
    assert_equal "Inline note", card.note
  end

  test "inline panel shows an error for a card without a head and keeps the form open" do
    quick_sign_in(@owner)
    visit category_pile_path(@category, @pile)

    click_link "Add new card to this pile"
    click_button "Save card"

    assert_selector "#add-card-target .notification.is-danger"
    assert_text "Add New Card"
    assert_equal 1, @pile.cards.count
  end

  test "inline panel can be closed with Cancel and with the x button" do
    quick_sign_in(@owner)
    visit category_pile_path(@category, @pile)

    click_link "Add new card to this pile"
    assert_text "Add New Card"
    within("#add-card-target") { click_link "Cancel" }
    assert_no_text "Add New Card"
    assert_link "Add new card to this pile"

    click_link "Add new card to this pile"
    assert_text "Add New Card"
    find("#add-card-target a[aria-label='Close']").click
    assert_no_text "Add New Card"
    assert_link "Add new card to this pile"
    assert_equal 1, @pile.cards.count
  end

  # --- cards: several at once ----------------------------------------------

  test "owner adds several cards in a row and removes one from the card list" do
    quick_sign_in(@owner)
    visit category_pile_path(@category, @pile)

    %w[Alpha Bravo Charlie].each do |head|
      click_link "Add new card to this pile"
      fill_in "Head", with: head
      fill_trix 0, "#{head} question"
      fill_trix 1, "#{head} answer"
      click_button "Save card"
      assert_selector "[id$=cards-list]", text: head
    end
    assert_equal 4, @pile.cards.count
    assert_selector "[id$=cards-list] tr", count: 4

    visit category_pile_cards_path(@category, @pile)
    assert_text "Bravo"
    victim = @pile.cards.find_by!(head: "Bravo")
    click_confirming(accept: true) { within("#card_#{victim.id}") { find("button[aria-label='Delete']").click } }

    assert_no_text "Bravo"
    assert_not Card.exists?(victim.id)
    assert_equal 3, @pile.cards.count
  end

  # --- other users ---------------------------------------------------------

  test "another user sees the pile but none of the owner's controls" do
    quick_sign_in(@other)
    visit category_pile_path(@category, @pile)

    assert_text "Test Pile"
    assert_text "Test Card"
    assert_no_link "Add new card to this pile"
    assert_no_link "Edit pile"
    assert_no_selector ".level .buttons button", text: "Delete"
    assert_no_selector "input[aria-label='Published']"
    assert_no_selector "[id$=cards-list] a[aria-label='Edit']"
    assert_no_selector "[id$=cards-list] button[aria-label='Delete']"
  end

  test "another user cannot open the owner's new-card or edit forms" do
    quick_sign_in(@other)

    visit new_category_pile_card_path(@category, @pile)
    assert_text "You are not authorized"

    visit edit_category_pile_card_path(@category, @pile, @card)
    assert_text "You are not authorized"

    visit edit_category_pile_path(@category, @pile)
    assert_text "You are not authorized"
  end

  test "another user cannot create, change or delete the owner's resources with hand-made requests" do
    quick_sign_in(@other)
    # CSRF protection is off in the test environment, so these requests exercise the
    # authorization rules (CanCan), not the CSRF check.
    visit category_pile_path(@category, @pile)
    pile_path = category_pile_path(@category, @pile)
    card_path = category_pile_card_path(@category, @pile, @card)

    send_request("POST", category_pile_cards_path(@category, @pile), body: "card[head]=Sneaky&card[front]=f&card[back]=b")
    send_request("PATCH", card_path, body: "card[head]=Hijacked")
    send_request("PATCH", pile_path, body: "pile[name]=Hijacked")
    send_request("PATCH", toggle_publish_category_pile_card_path(@category, @pile, @card))
    send_request("DELETE", card_path)
    send_request("DELETE", pile_path)

    assert_not Card.exists?(head: "Sneaky"), "another user must not add cards to the owner's pile"
    assert_equal "Test Card", @card.reload.head
    assert @card.published?
    assert_equal "Test Pile", @pile.reload.name
    assert Pile.exists?(@pile.id)
    assert Card.exists?(@card.id)
  end

  test "guests cannot open the new-card or new-pile forms" do
    visit new_category_pile_card_path(@category, @pile)
    assert_no_selector "form.box"
    assert_no_field "Head"

    visit new_category_pile_path(@category)
    assert_no_field "Name"
    assert_equal 1, @category.piles.count
  end

  # --- cascade -------------------------------------------------------------

  test "deleting a pile removes its cards but not the category or other piles" do
    survivor = @category.piles.create!(name: "Survivor Pile", user: @owner, published: true)
    survivor_card = survivor.cards.create!(head: "Survivor Card", front: "q", back: "a", published: true)
    extra = @pile.cards.create!(head: "Second Card", front: "q2", back: "a2", published: true)
    doomed_ids = [ @card.id, extra.id ]

    quick_sign_in(@owner)
    visit category_pile_path(@category, @pile)
    click_confirming(accept: true) { find(".level .buttons").click_button "Delete" }

    assert_text "Pile was successfully destroyed."
    assert_not Pile.exists?(@pile.id)
    assert_empty Card.where(id: doomed_ids)
    assert_empty ActionText::RichText.where(record_type: "Card", record_id: doomed_ids)

    assert Category.exists?(@category.id)
    assert Pile.exists?(survivor.id)
    assert Card.exists?(survivor_card.id)
  end

  test "cancelling the pile deletion keeps the pile and all its cards" do
    quick_sign_in(@owner)
    visit category_pile_path(@category, @pile)
    click_confirming(accept: false) { find(".level .buttons").click_button "Delete" }

    assert Pile.exists?(@pile.id)
    assert Card.exists?(@card.id)
    assert_text "Test Card"
  end
end
