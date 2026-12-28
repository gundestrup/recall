require "test_helper"

# Small query and predicate helpers on Category, and the recent scope of piles.
class CategoryHelpersTest < ActiveSupport::TestCase
  setup do
    @category = categories(:one)
    @user = users(:one)
  end

  test "pile and card counts read the counter columns" do
    assert_equal @category.piles_count, @category.pile_count
    assert_equal @category.cards_count, @category.card_count
  end

  test "popular piles are ordered by popularity and limited" do
    low = @category.piles.create!(name: "Low pile", user: @user, popularity: 1)
    high = @category.piles.create!(name: "High pile", user: @user, popularity: 99)

    result = @category.popular_piles(2).to_a

    assert_equal 2, result.size
    assert_equal high, result.first
    assert_not_includes result, low
  end

  test "public and private follow the category and its type" do
    category = Category.new(name: "Visibility", category_type: category_types(:one), published: true)
    category.category_type.published = true
    assert category.public?
    assert_not category.private?

    category.published = false
    assert category.private?

    category.published = true
    category.category_type.published = false
    assert category.private?
  end

  test "recent takes an optional limit" do
    2.times { |number| @category.piles.create!(name: "Recent #{number}", user: @user) }

    assert_equal 1, Pile.recent(1).to_a.size
    assert_operator Pile.recent.count, :>=, 2
  end
end
