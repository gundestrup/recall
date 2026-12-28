require "application_system_test_case"

# Browser tests for the Stimulus controllers in app/javascript/controllers.
class StimulusControllersTest < ApplicationSystemTestCase
  setup do
    @user = users(:two)
    @category = Category.create!(name: "Test Category", category_type: category_types(:one), published: true)
    @pile = @category.piles.create!(name: "Test Pile", user: @user, published: true)
    @card1 = @pile.cards.create!(head: "Card One", front: "Question one", back: "Answer one", published: true)
    @card2 = @pile.cards.create!(head: "Card Two", front: "Question two", back: "Answer two", published: true)
  end

  teardown { resize_browser(1400, 1400) }

  # dark_mode_controller
  test "dark mode button toggles the theme and remembers it after a reload" do
    visit root_path
    evaluate_script("localStorage.clear()")
    visit root_path
    assert_equal "light", theme

    find("#dark-mode-toggle").click
    assert_equal "dark", theme
    assert_equal "dark", evaluate_script("localStorage.getItem('theme')")

    visit root_path
    assert_equal "dark", theme

    find("#dark-mode-toggle").click
    assert_equal "light", theme
  end

  # theme.js
  test "a saved dark theme is set before the page body is drawn" do
    visit root_path
    execute_script("localStorage.setItem('theme', 'dark')")
    # Notes the theme at the moment <body> is added, which is before anything can be painted.
    script = page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source: <<~JS)
      new MutationObserver((_, observer) => {
        if (!document.body) return
        window.themeAtBody = document.documentElement.dataset.theme || "none"
        observer.disconnect()
      }).observe(document, { childList: true, subtree: true })
    JS
    visit root_path

    assert_equal "dark", evaluate_script("window.themeAtBody")
    assert_selector "#dark-mode-toggle .theme-icon-dark"
    assert_no_selector "#dark-mode-toggle .theme-icon-light"
  ensure
    page.driver.browser.execute_cdp("Page.removeScriptToEvaluateOnNewDocument", **script) if script
    execute_script("localStorage.clear()")
  end

  # dropdown_controller
  test "burger button opens and closes the navbar menu on a narrow screen" do
    resize_browser(600)
    visit root_path
    burger = find(".navbar-burger")
    assert_no_selector ".navbar-menu.is-active"
    assert_equal "false", burger["aria-expanded"]

    burger.click
    assert_selector ".navbar-menu.is-active"
    assert_equal "true", burger["aria-expanded"]

    burger.click
    assert_no_selector ".navbar-menu.is-active"
  end

  test "clicking outside closes the open navbar menu" do
    resize_browser(600)
    visit root_path
    find(".navbar-burger").click
    assert_selector ".navbar-menu.is-active"

    find("h1", match: :first).click
    assert_no_selector ".navbar-menu.is-active"
  end

  test "Escape closes the open menu and gives the focus back to its button" do
    resize_browser(600)
    visit root_path
    burger = find(".navbar-burger")
    burger.click
    execute_script("document.querySelector('.navbar-menu a').focus()")
    page.driver.browser.action.send_keys(:escape).perform

    assert_no_selector ".navbar-menu.is-active"
    assert_equal "false", burger["aria-expanded"]
    assert evaluate_script("document.activeElement.matches('.navbar-burger')")
  end

  test "Escape closes the language menu" do
    visit root_path
    find(".language-switch-button").click
    assert_selector ".dropdown.is-active"

    page.driver.browser.action.send_keys(:escape).perform
    assert_no_selector ".dropdown.is-active"
  end

  # flash_controller
  test "flash message can be dismissed with its close button" do
    ui_sign_in(@user) # the "signed in" flash only exists after a real sign-in
    assert_selector ".notification.is-success", text: /signed in/i
    find(".notification .delete").click
    assert_no_selector ".notification.is-success"
  end

  # card_reveal_controller
  test "learn page hides the answer until Reveal answer is clicked" do
    visit learn_category_pile_path(@category, @pile)
    assert_text "Question one"
    assert_no_text "Answer one"
    assert_button "Reveal answer"

    click_button "Reveal answer"
    assert_text "Answer one"
    assert_no_button "Reveal answer"
  end

  test "arrow down reveals the answer on the learn page" do
    visit learn_category_pile_path(@category, @pile)
    assert_no_text "Answer one"
    find("body").send_keys(:down)
    assert_text "Answer one"
  end

  test "a signed-in user rates cards with the buttons and the number keys" do
    quick_sign_in(@user)
    visit learn_category_pile_path(@category, @pile)
    assert_text "Question one"
    assert_no_button "Good"

    find("body").send_keys("3") # does nothing before the answer is shown
    click_button "Reveal answer"
    click_button "Good"
    assert_text "Question two"
    assert_no_text "Answer two"

    find("body").send_keys(:down)
    assert_text "Answer two"
    find("body").send_keys("4")
    assert_text "Question one"
    assert_equal [ [ @card1.id, 3 ], [ @card2.id, 4 ] ], CardReview.order(:id).pluck(:card_id, :rating)
  end

  # keyboard_navigation_controller (learn page)
  test "arrow right and left move between cards and arrow up returns to the pile" do
    visit learn_category_pile_path(@category, @pile)
    assert_text "Card 1 of 2"

    find("body").send_keys(:right)
    assert_text "Card 2 of 2"

    find("body").send_keys(:left)
    assert_text "Card 1 of 2"

    find("body").send_keys(:up)
    assert_current_path category_pile_path(@category, @pile)
  end

  test "Next and Previous buttons page through the cards" do
    visit learn_category_pile_path(@category, @pile)
    click_link "Next →"
    assert_text "Card 2 of 2"
    click_link "← Previous"
    assert_text "Card 1 of 2"
  end

  # keyboard_navigation_controller (pile page)
  test "arrow down on the pile page starts learning and arrow up goes to the category" do
    visit category_pile_path(@category, @pile)
    find("body").send_keys(:down)
    assert_current_path learn_category_pile_path(@category, @pile)

    visit category_pile_path(@category, @pile)
    find("body").send_keys(:up)
    assert_current_path category_path(@category)
  end

  test "arrow keys do not leave the pile page while a card is being written" do
    quick_sign_in(@user)
    visit category_pile_path(@category, @pile)
    click_link "Add new card"
    execute_script("window.visits = 0; addEventListener('turbo:before-visit', (event) => { window.visits++; event.preventDefault() })")

    find("#card_head").send_keys("Half-written", :down, :up)
    find("trix-editor", match: :first).send_keys("Draft", :down, :up)
    assert_equal 0, evaluate_script("window.visits")
    assert_field "card_head", with: "Half-written"

    execute_script("document.activeElement.blur()")
    find("body").send_keys(:down)
    assert_equal 1, evaluate_script("window.visits")
  end

  # tooltip_controller
  test "an icon-only button shows its label on hover and hides it again" do
    quick_sign_in(@user)
    visit category_pile_path(@category, @pile)
    button = find("#card_#{@card1.id} button[aria-label='Delete']")
    assert_no_selector ".tooltip"

    button.hover
    assert_selector ".tooltip", text: "Delete", count: 1
    inside = evaluate_script(<<~JS)
      (() => {
        const box = document.querySelector(".tooltip").getBoundingClientRect()
        return box.width > 0 && box.left >= 0 && box.top >= 0 && box.right <= innerWidth && box.bottom <= innerHeight
      })()
    JS
    assert inside, "the tooltip must be inside the window"

    find("h1").hover
    assert_no_selector ".tooltip"
  end

  test "keyboard focus shows the tooltip, and Escape hides it" do
    visit root_path
    execute_script("document.querySelector('.navbar-end').previousElementSibling.querySelector('a:last-of-type').focus()")
    page.driver.browser.action.send_keys(:tab).perform
    assert_equal "dark-mode-toggle", evaluate_script("document.activeElement.id")
    assert_selector ".tooltip", text: "Toggle dark mode"

    page.driver.browser.action.send_keys(:escape).perform
    assert_no_selector ".tooltip"
    assert_equal "dark-mode-toggle", evaluate_script("document.activeElement.id")
  end

  test "the tooltip goes away with its button" do
    quick_sign_in(@user)
    visit category_pile_path(@category, @pile)
    # The last row, because the row below a removed one would move under the pointer and show its own tooltip.
    find("#card_#{@card2.id} button[aria-label='Delete']").hover
    assert_selector ".tooltip"

    execute_script("document.querySelector('#card_#{@card2.id}').remove()")
    assert_no_selector ".tooltip"
  end

  # Icon sizes (application.scss)
  test "icon size classes work inside an icon container, and a button's icon fits its button" do
    visit root_path
    ratio = lambda do |html|
      evaluate_script(<<~JS, html)
        (function () {
          document.querySelector("main").insertAdjacentHTML("beforeend", `<div id="probe">${arguments[0]}</div>`)
          const svg = document.querySelector("#probe svg")
          const ratio = parseFloat(getComputedStyle(svg).width) / parseFloat(getComputedStyle(svg.parentElement).fontSize)
          document.querySelector("#probe").remove()
          return ratio
        }).apply(null, arguments)
      JS
    end
    helpers = ApplicationController.helpers

    { xs: 0.75, sm: 0.875, md: 1, lg: 1.5, xl: 2, xxl: 3 }.each do |size, expected|
      html = helpers.tag.span(helpers.lucide_icon(:edit, size: size), class: "icon is-large")
      assert_in_delta expected, ratio.call(html), 0.01, "icon #{size}"
    end
    { xs: 1, sm: 1, md: 1, lg: 1.5, xl: 1.5, xxl: 1.5 }.each do |size, expected|
      assert_in_delta expected, ratio.call(helpers.action_icon_button(:edit, "/", size: size)), 0.01, "button #{size}"
    end
  end

  # publish_toggle_controller
  test "owner can unpublish and republish a card with the publish checkbox" do
    quick_sign_in(@user)
    visit category_pile_card_path(@category, @pile, @card1)
    assert_selector ".tag", text: "Published"

    find("input[type=checkbox][aria-label='Published']").click
    assert_selector ".tag", text: "Unpublished"
    assert_not @card1.reload.published?

    find("input[type=checkbox][aria-label='Published']").click
    assert_selector ".tag", text: /\APublished\z/
    assert @card1.reload.published?
  end

  test "the publish checkbox goes back when the change could not be saved" do
    quick_sign_in(@user)
    visit category_pile_card_path(@category, @pile, @card1)
    page.driver.browser.network_conditions = { offline: true, latency: 0, throughput: 0 }

    find("input[type=checkbox][aria-label='Published']").click

    assert_selector "input[type=checkbox][aria-label='Published']:checked:not(:disabled)"
    assert_no_text "Saving"
    assert @card1.reload.published?
  ensure
    page.driver.browser.delete_network_conditions
  end

  test "guest sees the published status but no publish checkbox" do
    visit category_pile_card_path(@category, @pile, @card1)
    assert_selector ".tag", text: "Published"
    assert_no_selector "input[aria-label='Published']"
  end
end
