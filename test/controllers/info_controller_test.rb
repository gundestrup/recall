require "test_helper"

class InfoControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  fixtures :users, :roles, :user_roles, :categories, :piles, :cards

  setup do
    @user = users(:two)
    @admin = users(:one)
    @category = categories(:one)
    @pile = @category.piles.create!(name: "Test Pile", user: @user, published: true)
    @card = @pile.cards.create!(head: "Test Card", front: "Test Front", back: "Test Back", position: 1, published: true)
    @card.front.update!(body: "Test Front Content")
    @card.back.update!(body: "Test Back Content")
  end

  test "guest can visit the public index and see pile statistics" do
    get root_path

    assert_response :success
    assert_includes response.body, "Welcome to iReCALL"
    assert_includes response.body, "Most Popular Piles"
    assert_includes response.body, "Newest Piles"
    assert_includes response.body, @pile.name
  end

  test "authenticated regular user can visit the index" do
    sign_in @user

    get root_path

    assert_response :success
    assert_includes response.body, "Welcome to iReCALL"
    assert_includes response.body, @pile.name
  end

  test "authenticated admin can visit the index" do
    sign_in @admin

    get root_path

    assert_response :success
    assert_includes response.body, "Welcome to iReCALL"
    assert_includes response.body, @pile.name
  end

  test "public informational pages render their content" do
    {
      getting_started_info_index_path => "Getting Started with iReCALL",
      learning_info_index_path => "How learning works",
      about_info_index_path => "Who is behind iReCALL?",
      history_info_index_path => "iReCALL History",
    }.each do |path, text|
      get path

      assert_response :success, path
      assert_select "h1", text: text
    end
  end

  test "authenticated users can visit informational pages" do
    sign_in @user

    get getting_started_info_index_path
    assert_response :success
    assert_select "h1", text: "Getting Started with iReCALL"

    get learning_info_index_path
    assert_response :success
    assert_select "a[href=?]", user_path(@user, anchor: "learning")
    assert_select ".box a[href=?]", new_user_registration_path, 0
  end

  test "the old help page redirects to its place in getting started and keeps the language" do
    get help_info_index_path
    assert_redirected_to getting_started_info_index_path(anchor: "icons-and-features")
    assert_response :moved_permanently

    get help_info_index_path(locale: "da")
    assert_redirected_to getting_started_info_index_path(locale: "da", anchor: "icons-and-features")
  end

  test "every entry in the getting started contents points at a heading" do
    get getting_started_info_index_path

    targets = css_select("nav[aria-labelledby=contents] a").map { |link| link["href"].delete_prefix("#") }
    assert_equal css_select("div.content h2").map { |heading| heading["id"] }, targets
  end

  test "the learning page invites guests to sign up and shows the user's own daily limit" do
    get learning_info_index_path
    assert_select ".box a[href=?]", new_user_registration_path
    assert_includes response.body, "limited to 20 a day"
    assert_select "a[href=?]", "https://doi.org/10.1145/3534678.3539081"
    assert_select "img[src*=learning_ratings]"
    assert_select "img[src*=learning_progress]"

    @user.preference.update!(cards_per_session: 7)
    sign_in @user
    get learning_info_index_path
    assert_includes response.body, "limited to 7 a day"
  end

  test "getting started documents category and pile icons" do
    get getting_started_info_index_path

    assert_response :success
    assert_select "svg.lucide-tags"
    assert_select "svg.lucide-layers"
  end

  test "the layout links the favicon package and web manifest" do
    get root_path

    assert_response :success
    assert_select "link[rel='icon'][type='image/png'][sizes='96x96'][href*='favicon-96x96']"
    assert_select "link[rel='icon'][type='image/svg+xml'][href*='favicon'][href$='.svg']"
    assert_select "link[rel='shortcut icon'][href*='favicon'][href$='.ico']"
    assert_select "link[rel='apple-touch-icon'][sizes='180x180'][href*='apple-touch-icon']"
    assert_select "link[rel='manifest'][href='#{pwa_manifest_path(format: :json)}']"
    assert_select "meta[name='theme-color'][content='#ffffff']"
  end

  test "the web manifest serves the application icons" do
    get pwa_manifest_path(format: :json)

    assert_response :success
    assert_equal "application/json", response.media_type

    manifest = JSON.parse(response.body)
    assert_equal "iReCALL", manifest["name"]
    assert_equal [ "192x192", "512x512" ], manifest["icons"].map { |icon| icon["sizes"] }
    manifest["icons"].each do |icon|
      assert_match %r{\A/assets/favicon/web-app-manifest-.+\.png\z}, icon["src"]
    end
  end

  test "informational pages are translated to Danish" do
    {
      getting_started_info_index_path(locale: "da") => "Kom i gang med iReCALL",
      learning_info_index_path(locale: "da") => "Sådan fungerer læring",
      about_info_index_path(locale: "da") => "Hvem står bag iReCALL?",
      history_info_index_path(locale: "da") => "iReCALLs historie",
      statistics_info_index_path(locale: "da") => "Statistik",
      license_info_index_path(locale: "da") => "GNU Affero General Public License v3.0",
    }.each do |path, text|
      get path

      assert_response :success, path
      assert_select "h1", text: text
    end
  end

  test "index page is translated to Danish" do
    get root_path(locale: "da")

    assert_response :success
    assert_includes response.body, "Velkommen til iReCALL"
    assert_includes response.body, "Mest populære bunker"
    assert_includes response.body, "Nyeste bunker"
  end

  test "error page is translated to Danish" do
    get error404_info_index_path(locale: "da"), params: { path: "/findes-ikke" }

    assert_response :missing
    assert_includes response.body, "Fejl 404"
    assert_includes response.body, "Siden blev ikke fundet"
    assert_includes response.body, "/findes-ikke"
  end

  test "statistics page renders counts and all statistics sections" do
    get statistics_info_index_path

    assert_response :success
    assert_includes response.body, "Overview"
    assert_includes response.body, "Categories"
    assert_includes response.body, "Piles"
    assert_includes response.body, "Cards"
    assert_includes response.body, "Users"
    assert_includes response.body, "Most Popular Piles"
    assert_includes response.body, "Newest Piles"
    assert_includes response.body, "Updated Cards"
    assert_includes response.body, "Newest Cards"
    assert_includes response.body, "Top Card Creators"
    assert_includes response.body, "Top Pile Creators"
    assert_includes response.body, Category.count.to_s
    assert_includes response.body, Pile.count.to_s
    assert_includes response.body, Card.count.to_s
    assert_includes response.body, User.count.to_s
    assert_includes response.body, @card.head
  end

  test "authenticated users and admins can visit statistics" do
    sign_in @user
    get statistics_info_index_path
    assert_response :success
    assert_includes response.body, "Overview"

    sign_out @user
    sign_in @admin
    get statistics_info_index_path
    assert_response :success
    assert_includes response.body, "Overview"
  end

  test "license page renders the license content and links back to about" do
    get license_info_index_path

    assert_response :success
    assert_includes response.body, "GNU Affero General Public License v3.0"
    assert_includes response.body, "iReCALL is free software"
    assert_includes response.body, about_info_index_path
    assert_includes response.body, "The GNU Affero General Public License is a free"
  end

  test "error page renders the requested missing path and navigation" do
    get error404_info_index_path, params: { path: "/does-not-exist" }, headers: { "HTTP_REFERER" => root_url }

    assert_response :missing
    assert_includes response.body, "Error 404"
    assert_includes response.body, "Page Not Found"
    assert_includes response.body, "/does-not-exist"
    assert_includes response.body, root_path
  end

  test "index renders a valid RSS feed" do
    get info_index_path(format: :rss)

    assert_response :success
    assert_equal "application/rss+xml", response.media_type
    assert_select "rss[version='2.0'] channel" do
      assert_select "title", "Piles"
      assert_select "description", "Newest piles"
      assert_select "link", feeds_url
    end
    assert_select "item title", @pile.name
  end

  test "unknown info action returns a routing 404" do
    get "/info/not-an-action"

    assert_response :missing
    assert_includes response.body, "Page Not Found"
  end
end
