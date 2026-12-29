require "test_helper"

class UsersControllerTest < ActionDispatch::IntegrationTest
  test "uses the slug in profile URLs" do
    assert_equal "study-user", users(:two).to_param
    get "/users/study-user"
    assert_response :success
  end

  test "shows guests the public profile without the email" do
    get user_path(users(:two))
    assert_response :success
    assert_select "h1", text: users(:two).display_name
    assert_select "p.subtitle", count: 0
    assert_select "td", text: "Public Ability Pile"
    assert_select "td", text: "User Draft Pile", count: 0
  end

  test "shows the signed in user's profile with an edit link" do
    user = users(:two)
    post user_session_path, params: { user: { email: user.email, password: "password1234" } }

    get user_path(user)
    assert_response :success
    assert_select "h1", text: user.display_name
    assert_select "p.subtitle", text: user.email
    assert_select "a[href='#{edit_user_registration_path}']"
    assert_select "td", text: "User Draft Pile"
  end

  test "shows another user's profile with only published piles and no private details" do
    sign_in_as(users(:three))

    get user_path(users(:two))
    assert_response :success
    assert_select "h1", text: users(:two).display_name
    assert_select "p.subtitle", count: 0
    assert_select "td", text: "Public Ability Pile"
    assert_select "td", text: "Public Search Pile"
    assert_select "td", text: "User Draft Pile", count: 0
    assert_select "a[href='#{edit_user_registration_path}']", count: 0
  end

  test "sorts the pile table by the requested column" do
    piles = Pile.accessible_by(Ability.new(nil)).where(user: users(:two)).includes(:category).to_a
    values = { "pile" => :name, "category" => ->(pile) { pile.category.name }, "cards" => :cards_count, "created" => :created_at }
    piles.each_with_index { |pile, index| pile.update_columns(cards_count: index, created_at: index.days.ago) }
    assert_operator piles.size, :>, 1

    values.each do |sort, value|
      %w[asc desc].each do |direction|
        get user_path(users(:two), sort: sort, direction: direction)

        shown = css_select("table a[href*='/piles/']").map(&:text).filter_map { |name| piles.find { |pile| pile.name == name.strip } }
        assert_equal piles.size, shown.size, sort
        sorted = shown.map(&value.to_proc)
        assert_equal direction == "asc" ? sorted.sort : sorted.sort.reverse, sorted, "#{sort} #{direction}"
      end
    end
  end

  test "ignores a sort column that does not exist" do
    get user_path(users(:two), sort: "id; DROP TABLE piles", direction: "sideways")

    assert_response :success
    assert_select "td", text: "Public Ability Pile"
  end

  private

  def sign_in_as(user)
    post user_session_path, params: { user: { email: user.email, password: "password1234" } }
  end
end
