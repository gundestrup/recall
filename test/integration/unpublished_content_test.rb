# frozen_string_literal: true

require "test_helper"

class UnpublishedContentTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  HIDDEN_CARD = "Hidden draft card"
  HIDDEN_PILE = "Hidden draft pile"

  setup do
    type = CategoryType.create!(name: "Visibility type", published: true)
    @category = Category.create!(name: "Visibility category", category_type: type, published: true)
    @owner = users(:two)
    @pile = @category.piles.create!(name: "Visible pile", user: @owner, published: true)
    @pile.cards.create!(head: "Visible card", front: "front", published: true)
    @pile.cards.create!(head: HIDDEN_CARD, front: "front", published: false)
    draft = @category.piles.create!(name: HIDDEN_PILE, user: @owner, published: false)
    draft.cards.create!(head: "Card in a draft pile", front: "front", published: true)
  end

  test "guests do not see unpublished cards of a public pile" do
    [ nil, :json, :xml ].each do |format|
      get category_pile_path(@category, @pile, format: format)

      assert_response :success
      assert_includes response.body, "Visible card", "format: #{format || :html}"
      assert_not_includes response.body, HIDDEN_CARD, "format: #{format || :html}"
    end
  end

  test "guests do not see unpublished piles or cards in category JSON" do
    get category_path(@category, format: :json)

    assert_response :success
    piles = response.parsed_body["piles"]
    assert_equal [ "Visible pile" ], piles.map { |pile| pile["name"] }
    assert_equal [ "Visible card" ], piles.first["cards"].map { |card| card["head"] }
    assert_not piles.first.key?("user_id")
  end

  test "guests do not see drafts on the front page, its RSS feed or the statistics page" do
    Pile.find_by!(name: HIDDEN_PILE).update_columns(popularity: 99_999)

    [ root_path, info_index_path(format: :rss), statistics_info_index_path ].each do |path|
      get path

      assert_response :success, path
      assert_includes response.body, "Visible pile", path
      [ HIDDEN_PILE, HIDDEN_CARD, "Card in a draft pile" ].each do |hidden|
        assert_not_includes response.body, hidden, path
      end
    end
  end

  test "public statistics count only what everyone can see" do
    Pile.find_by!(name: HIDDEN_PILE).update_columns(popularity: 99_999)
    guest = Ability.new(nil)
    stats = ApplicationRecord.detailed_statistics

    assert_equal Category.accessible_by(guest).count, stats[:total_categories]
    assert_equal Pile.accessible_by(guest).count, stats[:total_piles]
    assert_equal Card.accessible_by(guest).count, stats[:total_cards]
    assert_operator stats[:total_cards], :<, Card.count

    public_cards = Card.accessible_by(guest).to_a.count { |card| card.owner == @owner }
    public_popularity = Pile.accessible_by(guest).to_a.select { |pile| pile.user == @owner }.sum(&:popularity)
    cards_entry = stats[:top_card_creators].find { |entry| entry[:user] == @owner }
    piles_entry = stats[:top_pile_creators].find { |entry| entry[:user] == @owner }
    assert_equal public_cards, cards_entry[:cards_count]
    assert_equal public_popularity, piles_entry&.fetch(:total_popularity).to_i
    assert_not_includes cards_entry[:top_piles].map(&:name), HIDDEN_PILE
  end

  test "the admin dashboard still counts everything" do
    sign_in users(:one)
    get admin_root_path

    assert_select ".title", text: Card.count.to_s
    assert_equal Card.count, @controller.instance_variable_get(:@total_cards)
  end

  test "the public pages hide piles and cards of an unpublished category or category type" do
    [ @category, @category.category_type ].each do |hidden_parent|
      hidden_parent.update!(published: false)

      [ root_path, statistics_info_index_path, feeds_path, feeds_path(format: :json), feeds_path(format: :xml),
        feeds_path(format: :rss), global_feeds_path(format: :json) ].each do |path|
        get path

        assert_response :success, path
        [ "Visible pile", "Visible card", @category.name ].each do |hidden|
          assert_not_includes response.body, hidden, "#{path} with #{hidden_parent.class} unpublished"
        end
      end

      get category_feeds_path(id: @category, format: :json)
      assert_response :not_found

      hidden_parent.update!(published: true)
    end
  end

  test "signed-in users are not subscribed to admin live updates" do
    [ @owner, users(:three) ].each do |user|
      sign_in user
      get category_pile_path(@category, @pile)

      assert_response :success
      streams = css_select("turbo-cable-stream-source").map do |source|
        Turbo.signed_stream_verifier.verified(source["signed-stream-name"])
      end
      assert_not_empty streams
      assert_empty streams.grep(/\Aadmin:/), user.name
    end
  end

  test "owners still see their own drafts" do
    sign_in @owner

    get category_pile_path(@category, @pile, format: :json)
    assert_includes response.body, HIDDEN_CARD

    get category_path(@category, format: :json)
    assert_includes response.body, HIDDEN_PILE
    assert_includes response.body, HIDDEN_CARD
  end
end
