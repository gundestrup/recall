require "application_system_test_case"

# Drops an image into the real editor, saves the card and checks that the browser can show it.
class CardImagesSystemTest < ApplicationSystemTestCase
  test "an image added to a card is uploaded and shown, and survives an edit" do
    owner = users(:two)
    category = Category.create!(name: "Image Category", category_type: category_types(:one), published: true)
    pile = category.piles.create!(name: "Image Pile", user: owner, published: true)

    quick_sign_in(owner)
    visit new_category_pile_card_path(category, pile)
    fill_in "Head", with: "Card with image"
    fill_trix 0, "Look: "
    add_image
    assert_selector "trix-editor figure img", wait: 15
    assert_no_selector "trix-editor progress", wait: 15
    click_button "Create Card"

    assert_text "Card was successfully created."
    card = pile.cards.find_by!(head: "Card with image")
    visit category_pile_card_path(category, pile, card)
    assert_image_loaded

    click_link "Edit"
    assert_selector "trix-editor figure img", wait: 15
    fill_in "Head", with: "Renamed image card"
    click_button "Update Card"
    assert_text "Renamed image card"
    visit category_pile_card_path(category, pile, card)
    assert_image_loaded
  end

  test "both editors have an attach button that offers images only" do
    open_card_form
    assert_selector "[data-trix-action=attachFiles]", count: 2

    # Keep the browser from opening its file window, which a test cannot close.
    page.execute_script("window.addEventListener('click', event => { if (event.target.type === 'file') event.preventDefault() })")
    all("[data-trix-action=attachFiles]").each do |button|
      inside = page.evaluate_script("arguments[0].getBoundingClientRect().right <= document.querySelector('form.box').getBoundingClientRect().right", button)
      assert inside, "the attach button must be inside the form"

      button.click
      assert_equal "image/png,image/jpeg,image/gif,image/webp", find("input[type=file]", visible: :all)[:accept]
    end
  end

  test "both editors show only the buttons that cards need" do
    open_card_form

    all("trix-toolbar", count: 2).each do |toolbar|
      buttons = toolbar.all(".trix-button-row button").map { |button| button["data-trix-attribute"] || button["data-trix-action"] }
      assert_equal %w[bold italic heading1 bullet number attachFiles undo redo], buttons
    end
  end

  test "a file that is not allowed is refused with an explanation" do
    open_card_form

    [ [ "notes.pdf", "application/pdf", 10 ], [ "huge.png", "image/png", 5.megabytes + 1 ] ].each do |name, type, size|
      assert_no_selector "[role=alert]"
      insert_file(name, type, size)
      assert_selector "[role=alert]", text: "Only PNG, JPEG, GIF and WebP pictures of at most 5 MB can be added."
      assert_no_selector "trix-editor figure"
      page.execute_script("document.querySelector('[role=alert]').hidden = true")
    end
    assert_equal 0, ActiveStorage::Blob.count
  end

  test "the message goes away when a picture is accepted" do
    open_card_form
    insert_file("notes.pdf", "application/pdf", 10)
    assert_selector "[role=alert]"

    add_image

    assert_selector "trix-editor figure img", wait: 15
    assert_no_selector "[role=alert]"
  end

  test "only pages with an editor load it" do
    visit root_path
    assert_not_includes loaded_scripts, "trix"

    open_card_form
    assert_includes loaded_scripts, "trix"
  end

  private

  def loaded_scripts
    page.evaluate_script("performance.getEntriesByType('resource').map(entry => entry.name).filter(name => name.endsWith('.js')).join()")
  end

  def open_card_form
    category = Category.create!(name: "Image Category", category_type: category_types(:one), published: true)
    pile = category.piles.create!(name: "Image Pile", user: users(:two), published: true)
    quick_sign_in(users(:two))
    visit new_category_pile_card_path(category, pile)
    fill_trix 1, "Ready"
  end

  def insert_file(name, type, size)
    page.execute_script(<<~JS, name, type, size)
      const [name, type, size] = arguments
      document.querySelector("trix-editor").editor.insertFile(new File([new Uint8Array(size)], name, { type }))
    JS
  end

  def add_image
    page.execute_script(<<~JS, Base64.strict_encode64(Rails.public_path.join("icon.png").binread))
      const bytes = Uint8Array.from(atob(arguments[0]), character => character.charCodeAt(0))
      document.querySelector("trix-editor").editor.insertFile(new File([bytes], "icon.png", { type: "image/png" }))
    JS
  end

  def assert_image_loaded
    image = find(".trix-content img", wait: 15)
    loaded = false
    50.times do
      break if (loaded = page.evaluate_script("arguments[0].complete && arguments[0].naturalWidth > 0", image))

      sleep 0.1
    end
    assert loaded, "the browser could not load #{image[:src]}"
  end
end
