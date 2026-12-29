# Helper methods for system testing
# Provides factory methods for creating test data
module SystemTestHelper
  def create_user(email: "test@example.com", password: "password1234", name: "Test User", role: :user)
    # Use existing fixtures for system tests
    user = users(:two)  # Regular user
    user
  end

  def create_admin_user(email: "admin@example.com", password: "password1234", name: "Admin User")
    # Use fixture for admin user - users(:one) is the admin
    user = users(:one)
    user
  end

  def create_category(name: "Test Category", published: false)
    Category.create!(
      name: name,
      category_type: category_types(:one),
      published: published
    )
  end

  def create_pile(category: nil, user: nil, name: "Test Pile", published: false)
    category ||= create_category
    user ||= create_user
    category.piles.create!(
      name: name,
      user: user,
      published: published
    )
  end

  def create_card(pile: nil, user: nil, front: "Test Question", back: "Test Answer")
    pile ||= create_pile
    user ||= pile.user

    card_attributes = { front: front, back: back, head: front }
    pile.cards.create!(card_attributes)
  end

  def accept_confirm(...)
    accept_alert(...)
  end
end

# Helpers for click-through browser tests (real form sign-in, Trix editor, viewport size).
module UiTestHelper
  PASSWORD = "password1234".freeze

  def ui_sign_in(user, password: PASSWORD, wait: true)
    visit new_user_session_path
    fill_in "Email", with: user.email
    fill_in "Password", with: password
    find("main form button[type=submit]").click
    assert_button "Sign out", wait: 15 if wait
  end

  # Signs the user in without the form (Warden's login_as) and loads the home page, which leaves the
  # browser in the same place as ui_sign_in. Use it where sign-in is only the set-up; the tests
  # that are about signing in (auth_flow, public_caching) keep using ui_sign_in.
  def quick_sign_in(user)
    login_as(user, scope: :user)
    visit root_path
    assert_button "Sign out", wait: 15
  end

  # Waits for the guest header, so a following visit cannot race the sign-out request.
  def ui_sign_out
    click_button "Sign out"
    assert_link "Sign in", wait: 15
  end

  # Types into the nth Trix editor on the page (0 = front, 1 = back on the card form). Waits until
  # the editor has initialised and retries if the page re-renders (stale node) mid-call.
  def fill_trix(index, text)
    attempts = 0
    begin
      attempts += 1
      all("trix-editor", minimum: index + 1, wait: 15)
      Timeout.timeout(15) { sleep 0.1 until page.evaluate_script("!!document.querySelectorAll('trix-editor')[#{index}].editor") }
      page.execute_script("document.querySelectorAll('trix-editor')[#{index}].editor.insertString(arguments[0])", text)
    rescue Selenium::WebDriver::Error::WebDriverError, Capybara::ElementNotFound
      retry if attempts < 3
      raise
    end
  end

  def resize_browser(width, height = 900)
    page.driver.browser.manage.window.resize_to(width, height)
  end

  def theme
    evaluate_script("document.documentElement.dataset.theme")
  end
end
