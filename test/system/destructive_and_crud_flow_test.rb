require "application_system_test_case"

# Click-through tests for: account deletion, category type CRUD, and the
# publish toggles shown in category / card table rows.
class DestructiveAndCrudFlowTest < ApplicationSystemTestCase
  setup do
    @admin = users(:one)
    @user = users(:two)
  end

  # The confirm dialog is wired by Turbo; clicking before it has loaded submits without one.
  def wait_for_turbo
    assert_selector "body"
    Timeout.timeout(Capybara.default_max_wait_time) do
      sleep 0.1 until page.evaluate_script("typeof window.Turbo !== 'undefined'")
    end
  end

  # A click that lands while the page is still swapping its DOM right after load can be
  # swallowed (no confirm() call, nothing submitted). Retrying is safe because no request was
  # sent; if the dialog never shows after three tries the test fails.
  def click_with_confirm(accept:, tries: 3)
    attempts = 0
    begin
      send(accept ? :accept_confirm : :dismiss_confirm, wait: 3) { yield }
    rescue Capybara::ModalNotFound
      attempts += 1
      retry if attempts < tries
      raise
    end
  end

  # Deterministic variant for the account button: stub window.confirm, click until Turbo
  # actually calls it (an early click can be lost), and return the message it showed.
  def click_and_answer_confirm(button, accept:)
    page.execute_script("window.__confirms = []; window.confirm = function(m) { window.__confirms.push(m); return #{accept}; }")
    3.times do
      # DOM-level click: a real mouse click can be lost when parallel Chrome workers are starved.
      page.execute_script("arguments[0].click()", find_button(button))
      deadline = Time.now + 2
      loop do
        calls = begin
          page.evaluate_script("window.__confirms.length")
        rescue Selenium::WebDriver::Error::JavascriptError
          1 # page navigated away after the confirm was accepted
        end
        return calls if calls.positive? || Time.now > deadline

        sleep 0.1
      end
    end
    0
  end

  # --- account deletion ----------------------------------------------------

  def create_throwaway_user
    User.create!(email: "throwaway@example.com", name: "Throw Away", title: "Tester",
                 password: UiTestHelper::PASSWORD, password_confirmation: UiTestHelper::PASSWORD,
                 confirmed_at: Time.current)
  end

  test "user can cancel the account deletion confirmation and stays signed in" do
    user = create_throwaway_user
    quick_sign_in(user)
    visit edit_user_registration_path
    wait_for_turbo
    fill_in "Your password, to delete the account", with: UiTestHelper::PASSWORD

    assert_operator click_and_answer_confirm("Cancel my account", accept: false), :>=, 1,
                    "expected a confirmation before deleting the account"

    assert User.exists?(user.id)
    assert_button "Sign out"
  end

  test "user deletes their own account after confirming" do
    user = create_throwaway_user
    quick_sign_in(user)
    visit edit_user_registration_path
    wait_for_turbo
    fill_in "Your password, to delete the account", with: UiTestHelper::PASSWORD

    assert_operator click_and_answer_confirm("Cancel my account", accept: true), :>=, 1,
                    "expected a confirmation before deleting the account"

    assert_link "Sign in", wait: 15
    assert_not User.exists?(user.id)
    visit new_user_session_path
    fill_in "Email", with: user.email
    fill_in "Password", with: UiTestHelper::PASSWORD
    find("main form button[type=submit]").click
    assert_no_button "Sign out"
  end

  test "edit account page has a working Back to iReCALL link" do
    quick_sign_in(@user)
    visit edit_user_registration_path
    click_link "Back to iReCALL"
    assert_current_path root_path
  end

  # --- category types ------------------------------------------------------

  test "admin creates a category type from the index" do
    quick_sign_in(@admin)
    visit category_types_path
    click_link "New Category Type"
    assert_current_path new_category_type_path

    fill_in "Name", with: "Click Created Type"
    check "Published and visible to regular users"
    click_button "Create Category Type"

    assert_text "Click Created Type"
    created = CategoryType.find_by!(name: "Click Created Type")
    assert created.published?
    assert_current_path category_types_path
  end

  test "creating a category type without a name shows an error and Cancel returns to the index" do
    quick_sign_in(@admin)
    visit new_category_type_path
    page.execute_script("document.querySelector('input[name=\"category_type[name]\"]').removeAttribute('required')")
    click_button "Create Category Type"
    assert_no_selector ".notification.is-success"
    assert_selector ".is-danger, .help.is-danger", wait: 5

    click_link "Cancel"
    assert_current_path category_types_path
  end

  test "admin edits a category type from the row, the show page, and Back works" do
    type = CategoryType.create!(name: "Editable Type", published: false)
    quick_sign_in(@admin)
    visit category_types_path

    within("##{ActionView::RecordIdentifier.dom_id(type)}") { find("a[aria-label='Edit']").click }
    assert_current_path edit_category_type_path(type)
    fill_in "Name", with: "Renamed Type"
    click_button "Update Category Type"

    assert_text "Renamed Type"
    assert_equal "Renamed Type", type.reload.name

    visit category_type_path(type)
    within(".card-footer") { click_link "Edit" }
    assert_current_path edit_category_type_path(type)
    click_link "Cancel"

    visit category_type_path(type)
    click_link "Back to Category Types"
    assert_current_path category_types_path
  end

  test "admin deletes a category type after confirming, and can cancel" do
    type = CategoryType.create!(name: "Doomed Type", published: true)
    quick_sign_in(@admin)
    visit category_types_path
    wait_for_turbo
    row = "##{ActionView::RecordIdentifier.dom_id(type)}"

    click_with_confirm(accept: false) { within(row) { find("button[aria-label='Delete']").click } }
    assert CategoryType.exists?(type.id)

    click_with_confirm(accept: true) { within(row) { find("button[aria-label='Delete']").click } }
    assert_no_selector row
    assert_not CategoryType.exists?(type.id)
  end

  test "regular user sees no create, edit or delete controls for category types" do
    quick_sign_in(@user)
    visit category_types_path
    assert_no_link "New Category Type"
    assert_no_selector "button[aria-label='Delete']"
  end

  # --- publish toggles in table rows --------------------------------------

  test "admin toggles a category's published state from the category row" do
    category = Category.create!(name: "Toggle Category", category_type: category_types(:one), published: true)
    quick_sign_in(@admin)
    visit category_type_path(category_types(:one))
    visit categories_path
    box = "#category_#{category.id}_publish_toggle"

    within(box) { find("input[aria-label='Published']").click }
    assert_selector "#{box} .tag", text: "Unpublished"
    assert_not category.reload.published?

    within(box) { find("input[aria-label='Published']").click }
    assert_selector "#{box} .tag", text: /\APublished\z/
    assert category.reload.published?
  end

  test "owner toggles a card's published state from the pile's card table row" do
    category = Category.create!(name: "Row Toggle Category", category_type: category_types(:one), published: true)
    pile = category.piles.create!(name: "Row Toggle Pile", user: @user, published: true)
    card = pile.cards.create!(head: "Row Card", front: "Q", back: "A", published: true)
    quick_sign_in(@user)
    visit category_pile_path(category, pile)
    box = "#card_#{card.id}_publish_toggle"

    within(box) { find("input[aria-label='Published']").click }
    assert_selector "#{box} .tag", text: "Unpublished"
    assert_not card.reload.published?

    within(box) { find("input[aria-label='Published']").click }
    assert_selector "#{box} .tag", text: /\APublished\z/
    assert card.reload.published?
  end

  test "regular user cannot toggle a category's published state" do
    category = Category.create!(name: "Locked Category", category_type: category_types(:one), published: true)
    quick_sign_in(@user)
    visit categories_path
    assert_no_selector "#category_#{category.id}_publish_toggle input[aria-label='Published']"
  end
end
