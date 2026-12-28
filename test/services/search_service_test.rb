require "test_helper"

class SearchServiceTest < ActiveSupport::TestCase
  fixtures :users, :roles, :user_roles, :categories, :piles, :cards, :category_types

  include SharedTestHelper

  def setup
    setup_authenticated_user
    setup_test_data
    setup_private_data
    @guest = nil

    # Create additional published content for search testing
    @published_category = @category
    @published_pile = @pile
    @published_card = @card

    # Create unpublished content owned by admin (accessible only to admin)
    @other_user = @admin
    @other_pile = @published_category.piles.create!(name: "Other User Pile", user: @other_user, published: false)
    @other_card = @other_pile.cards.create!(head: "Other User Card", front: "Other Front", back: "Other Back", position: 1, published: false)

    # Add Action Text content for all cards
    [ @published_card, @private_card, @other_card ].each do |card|
      card.front.update(body: "#{card.head} Front Content")
      card.back.update(body: "#{card.head} Back Content")
    end
  end

  test "blank queries return an empty public result" do
    results = SearchService.new(query: "  ").results

    assert_equal 0, results[:total_count]
    assert results[:empty_state]
    assert_empty results[:categories].to_a
    assert_empty results[:piles].to_a
    assert_empty results[:cards].to_a
  end

  test "guests receive published matching categories, piles, and cards only" do
    category_results = SearchService.new(query: "Oto", user: @guest).results
    content_results = SearchService.new(query: "Test", user: @guest).results

    assert_includes category_results[:categories].map(&:name), @published_category.name
    assert_includes content_results[:piles].map(&:name), @published_pile.name
    assert_includes content_results[:cards].map(&:head), @published_card.head
    assert_not_includes content_results[:piles].map(&:name), @private_pile.name
    assert_not_includes content_results[:cards].map(&:head), @private_card.head
    assert_not_includes content_results[:piles].map(&:name), @other_pile.name
    assert_not_includes content_results[:cards].map(&:head), @other_card.head
    assert_not content_results[:empty_state]
  end

  test "guests cannot discover unpublished content" do
    results = SearchService.new(query: "Private", user: @guest).results

    assert_empty results[:categories].to_a
    assert_empty results[:piles].to_a
    assert_empty results[:cards].to_a
    assert_equal 0, results[:total_count]
    assert results[:empty_state]
  end

  test "regular users receive their own unpublished piles and cards but not another user's" do
    own_results = SearchService.new(query: "Private", user: @user).results
    other_results = SearchService.new(query: "Other", user: @user).results

    assert_includes own_results[:piles].map(&:name), @private_pile.name
    assert_includes own_results[:cards].map(&:head), @private_card.head
    assert_empty other_results[:piles].to_a
    assert_empty other_results[:cards].to_a
    assert_equal 0, other_results[:total_count]
  end

  test "admins receive unpublished content regardless of owner" do
    private_results = SearchService.new(query: "Private", user: @admin).results
    other_results = SearchService.new(query: "User", user: @admin).results

    assert_includes private_results[:piles].map(&:name), @private_pile.name
    assert_includes private_results[:cards].map(&:head), @private_card.head
    assert_includes other_results[:piles].map(&:name), @other_pile.name
    assert_includes other_results[:cards].map(&:head), @other_card.head
    assert_operator private_results[:total_count], :>, 0
    assert_operator other_results[:total_count], :>, 0
  end

  test "name sorting is reflected in returned records" do
    category_a = Category.create!(name: "Sort Category Alpha", category_type: category_types(:one), published: true)
    category_b = Category.create!(name: "Sort Category Beta", category_type: category_types(:one), published: true)
    pile_a = @published_category.piles.create!(name: "Sort Pile Alpha", user: @user, published: true)
    pile_b = @published_category.piles.create!(name: "Sort Pile Beta", user: @user, published: true)
    card_a = @published_pile.cards.create!(head: "Sort Card Alpha", position: 20, published: true)
    card_b = @published_pile.cards.create!(head: "Sort Card Beta", position: 21, published: true)

    category_results = SearchService.new(query: "Sort Category", sort: "name", user: @guest).results
    pile_results = SearchService.new(query: "Sort Pile", sort: "name", user: @guest).results
    card_results = SearchService.new(query: "Sort Card", sort: "name", user: @guest).results

    assert_equal [ category_a.name, category_b.name ].sort, category_results[:categories].map(&:name).sort
    assert_equal [ pile_a.name, pile_b.name ].sort, pile_results[:piles].select { |pile| pile.name.start_with?("Sort") }.map(&:name).sort
    assert_equal [ card_a.head, card_b.head ].sort, card_results[:cards].select { |card| card.head.start_with?("Sort") }.map(&:head).sort
    assert_equal 2, category_results[:categories].size
    assert_equal 2, pile_results[:piles].count { |pile| pile.name.start_with?("Sort") }
    assert_equal 2, card_results[:cards].count { |card| card.head.start_with?("Sort") }
  end

  test "reverse name sorting is reflected in returned records" do
    Category.create!(name: "Reverse Category Alpha", category_type: category_types(:one), published: true)
    Category.create!(name: "Reverse Category Beta", category_type: category_types(:one), published: true)
    @published_category.piles.create!(name: "Reverse Pile Alpha", user: @user, published: true)
    @published_category.piles.create!(name: "Reverse Pile Beta", user: @user, published: true)
    @published_pile.cards.create!(head: "Reverse Card Alpha", position: 30, published: true)
    @published_pile.cards.create!(head: "Reverse Card Beta", position: 31, published: true)

    ascending = SearchService.new(query: "Reverse", sort: "name", user: @guest).results
    descending = SearchService.new(query: "Reverse", sort: "name_reverse", user: @guest).results

    assert_equal ascending[:categories].map(&:name).sort, descending[:categories].map(&:name).sort
    assert_equal ascending[:piles].map(&:name).sort, descending[:piles].map(&:name).sort
    assert_equal ascending[:cards].map(&:head).sort, descending[:cards].map(&:head).sort
  end

  test "results are composable relations the caller paginates" do
    12.times do |index|
      Category.create!(name: format("Pagination Category %02d", index), category_type: category_types(:one), published: true)
    end

    results = SearchService.new(query: "Pagination", sort: "name", user: @guest).results

    assert_equal 12, results[:total_count]
    assert_equal 12, results[:categories].count
    assert_empty results[:piles].to_a
    assert_empty results[:cards].to_a

    pagy = Pagy::Offset.new(count: results[:categories].count, page: 2, limit: 10)
    second_page = results[:categories].offset(pagy.offset).limit(pagy.limit).to_a
    first_page_ids = results[:categories].offset(0).limit(pagy.limit).pluck(:id)

    assert_equal 2, second_page.size
    assert_equal 2, pagy.page
    assert_empty first_page_ids & second_page.map(&:id)
  end

  test "preloads locations used by search result rows" do
    results = SearchService.new(query: "Test", user: @guest).results
    pile = results[:piles].first
    card = results[:cards].first

    assert_predicate pile.association(:category), :loaded?
    assert_predicate card.association(:pile), :loaded?
    assert_predicate card.pile.association(:category), :loaded?
  end

  test "total count combines the public result collections" do
    results = SearchService.new(query: "Test", user: @guest).results

    expected_count = results[:categories].size + results[:piles].size + results[:cards].size

    assert_equal expected_count, results[:total_count]
    assert_equal results[:total_count].zero?, results[:empty_state]
  end

  test "cards are found by rich text in the front and back" do
    front_card = @published_pile.cards.create!(head: "Rich Front Card", position: 40, published: true)
    back_card = @published_pile.cards.create!(head: "Rich Back Card", position: 41, published: true)
    front_card.front.update!(body: "Distinctive front-only terminology")
    back_card.back.update!(body: "Distinctive back-only terminology")

    front_results = SearchService.new(query: "front-only", user: @guest).results
    back_results = SearchService.new(query: "back-only", user: @guest).results

    assert_includes front_results[:cards].map(&:id), front_card.id
    assert_includes back_results[:cards].map(&:id), back_card.id
  end

  test "a query with no matches produces an empty public result" do
    results = SearchService.new(query: "no-such-search-term", user: @guest).results

    assert_empty results[:categories].to_a
    assert_empty results[:piles].to_a
    assert_empty results[:cards].to_a
    assert_equal 0, results[:total_count]
    assert results[:empty_state]
  end
end
