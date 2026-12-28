# frozen_string_literal: true

require "application_system_test_case"

# The browser fires securitypolicyviolation in report-only mode too, so this shows what enforcing would break.
class ContentSecurityPolicySystemTest < ApplicationSystemTestCase
  setup do
    @user = create_user
    @category = create_category(published: true)
    @pile = create_pile(category: @category, user: @user, published: true)
    @card = create_card(pile: @pile)
    @listener = page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source: <<~JS)
      window.cspViolations = []
      document.addEventListener("securitypolicyviolation", (event) => {
        window.cspViolations.push(`${event.effectiveDirective} ${event.blockedURI}`)
      })
    JS
  end

  teardown { page.driver.browser.execute_cdp("Page.removeScriptToEvaluateOnNewDocument", **@listener) }

  test "pages stay within the policy" do
    quick_sign_in(@user)
    [ root_path, category_pile_path(@category, @pile), learn_category_pile_path(@category, @pile), license_info_index_path ].each do |path|
      visit path
      assert_selector "#dark-mode-toggle"
      assert_empty violations, path
    end

    visit edit_category_pile_card_path(@category, @pile, @card)
    fill_trix(0, "Typed under the policy")
    assert_empty violations
  end

  test "an injected inline script is reported" do
    visit root_path
    execute_script("document.body.append(Object.assign(document.createElement('script'), { textContent: 'window.injected = true' }))")

    assert_equal [ "script-src-elem inline" ], violations
  end

  private

  def violations = evaluate_script("window.cspViolations")
end
