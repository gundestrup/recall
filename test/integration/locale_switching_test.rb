require "test_helper"

class LocaleSwitchingTest < ActionDispatch::IntegrationTest
  fixtures :users, :roles, :user_roles, :categories, :category_types, :piles, :cards

  test "defaults to English with lang attribute" do
    get root_path
    assert_select "html[lang=en]"
    assert_select "nav a", text: "Categories"
  end

  test "locale param selects Danish" do
    get root_path(locale: "da")
    assert_select "html[lang=da]"
    assert_select "nav a", text: "Kategorier"
  end

  test "unsupported locale falls back to default" do
    get root_path(locale: "xx")
    assert_select "html[lang=en]"
  end

  test "Accept-Language picks Danish and the response varies on it" do
    get root_path, headers: { "Accept-Language" => "da-DK,da;q=0.9,en;q=0.5" }
    assert_select "html[lang=da]"
    assert_includes response.headers["Vary"], "Accept-Language"
  end

  test "Accept-Language with an unsupported language uses the default" do
    get root_path, headers: { "Accept-Language" => "fr-FR,fr;q=0.9" }
    assert_select "html[lang=en]"
  end

  test "locale param wins over Accept-Language and sticks to links" do
    get root_path(locale: "en"), headers: { "Accept-Language" => "da" }
    assert_select "html[lang=en]"
    assert_select "a[href*='locale=en']"
  end

  test "language switch links to the other language" do
    get root_path
    assert_select "footer a[hreflang=da][href*='locale=da']", text: /Dansk/
  end

  test "signed-in user's explicit choice is saved and reused" do
    user = users(:two)
    sign_in_as(user)
    get root_path(locale: "da")
    assert_equal "da", user.reload.locale
    get root_path, headers: { "Accept-Language" => "en" }
    assert_select "html[lang=da]"
  end

  test "locale does not leak into the next request" do
    get root_path(locale: "da")
    get root_path
    assert_select "html[lang=en]"
  end

  test "language switch shows the current language and offers only the other one" do
    get root_path
    assert_select "footer button.language-switch-button", text: /English/
    assert_select "footer button.language-switch-button img.language-flag"
    assert_select "footer .dropdown-menu a[hreflang=da]", text: /Dansk/
    assert_select "footer .dropdown-menu a[hreflang=da] img.language-flag"
    assert_select "footer .dropdown-menu a[hreflang=en]", count: 0

    get root_path(locale: "da")
    assert_select "footer button.language-switch-button", text: /Dansk/
    assert_select "footer .dropdown-menu a[hreflang=en]", text: /English/
    assert_select "footer .dropdown-menu a[hreflang=da]", count: 0
  end

  test "switch reflects the language chosen by Accept-Language" do
    get root_path, headers: { "Accept-Language" => "da" }
    assert_select "footer button.language-switch-button", text: /Dansk/
  end

  test "browser choice follows Accept-Language and forgets the saved language" do
    user = users(:two)
    sign_in_as(user)
    get root_path(locale: "da")
    assert_equal "da", user.reload.locale
    get root_path(locale: "browser"), headers: { "Accept-Language" => "en" }
    assert_select "html[lang=en]"
    assert_nil user.reload.locale
    assert_select "a[href*='locale=']", text: "Dansk"
    assert_select "footer button.language-switch-button", text: /English/
  end

  # --- signed-in user's default language ------------------------------------

  test "signed-in user saves a preferred language on the account page" do
    user = users(:two)
    sign_in_as(user)

    put user_registration_path, params: { user: { locale: "da", current_password: "password1234" } }
    assert_equal "da", user.reload.locale

    get root_path, headers: { "Accept-Language" => "en" }
    assert_select "html[lang=da]"
  end

  test "choosing Automatic clears the saved language and follows the browser again" do
    user = users(:two)
    user.update_column(:locale, "da")
    sign_in_as(user)

    put user_registration_path, params: { user: { locale: "", current_password: "password1234" } }
    assert_nil user.reload.locale

    get root_path, headers: { "Accept-Language" => "en" }
    assert_select "html[lang=en]"
  end

  test "a user whose saved language is Danish can switch back to Automatic and it sticks" do
    user = users(:two)
    user.update_column(:locale, "da")
    sign_in_as(user)

    get edit_user_registration_path, headers: { "Accept-Language" => "en" }
    assert_select "html[lang=da]"
    assert_select "form[action='#{user_registration_path}']" # saved preference adds no ?locale= to links

    put user_registration_path, params: { user: { locale: "", current_password: "password1234" } },
                                headers: { "Accept-Language" => "en" }
    assert_nil user.reload.locale
    follow_redirect!
    assert_select "html[lang=en]"
    assert_nil user.reload.locale, "following the redirect must not save the language again"
  end

  test "generated links carry the language only when it was chosen explicitly" do
    get root_path, headers: { "Accept-Language" => "da" }
    assert_select "html[lang=da]"
    assert_select "nav.navbar a[href*='locale=']", count: 0

    get root_path(locale: "da")
    assert_select "nav.navbar a[href*='locale=da']"
  end

  test "an unsupported preferred language is rejected" do
    user = users(:two)
    sign_in_as(user)

    put user_registration_path, params: { user: { locale: "xx", current_password: "password1234" } }
    assert_nil user.reload.locale
  end

  test "account page lists Automatic and every language, with the saved one selected" do
    user = users(:two)
    user.update_column(:locale, "da")
    sign_in_as(user)

    get edit_user_registration_path
    assert_select "select#user_locale option", count: 3
    assert_select "select#user_locale option[value='']", text: /Automati/ # "Automatic" / "Automatisk"
    assert_select "select#user_locale option[value=da][selected]", text: "Dansk"
    assert_select "select#user_locale option[value=en]", text: "English"
  end

  test "guests with no matching browser language get English" do
    get root_path, headers: { "Accept-Language" => "de-DE,de;q=0.9" }
    assert_select "html[lang=en]"
    assert_select "footer button.language-switch-button", text: /English/
  end

  test "Danish public pages have no missing translation keys" do
    category = categories(:one)
    paths = [
      root_path, search_index_path, categories_path, category_path(category),
      category_piles_path(category), feeds_path,
      getting_started_info_index_path, learning_info_index_path, about_info_index_path,
      history_info_index_path, license_info_index_path, statistics_info_index_path
    ]

    paths.each do |path|
      get path, params: { locale: "da" }

      assert_response :success, path
      assert_no_match(/translation missing/, response.body, path)
    end
  end

  private

  def sign_in_as(user)
    post user_session_path, params: { user: { email: user.email, password: "password1234" } }
  end

  test "after a refused form the language link leads back to the form" do
    form = { user: { email: "x", password: "short" } }

    post user_registration_path, params: form, headers: { "Referer" => new_user_registration_url }
    assert_response :unprocessable_content
    assert_select "footer a[hreflang=da][href=?]", "#{new_user_registration_path}?locale=da"

    # Refused twice without Turbo: the browser then names the address that only takes POST.
    [ user_registration_url, nil, "not a url" ].each do |referer|
      post user_registration_path, params: form, headers: { "Referer" => referer }.compact
      assert_select "footer a[hreflang=da][href=?]", "/?locale=da"
    end
  end
end
