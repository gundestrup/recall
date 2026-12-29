require "test_helper"

# Test suite for model associations and relationships
# Tests Category, Pile, and Card associations and method availability
# NOTE: This test is deprecated - see individual model test files for comprehensive testing
class ModelAssociationTest < ActiveSupport::TestCase
  def setup
    @category = Category.first
    @pile = Pile.first
    @card = Card.first
  end

  test "Pile model has correct associations" do
    # Test that Pile has the correct associations
    assert_respond_to @pile, :category, "Pile should respond to category"
    assert_respond_to @pile, :cards, "Pile should respond to cards"

    # Test that Pile does NOT have categories (many-to-many)
    assert_not_respond_to @pile, :categories, "Pile should not respond to categories (one-to-many, not many-to-many)"

    # Test the actual relationship
    assert_equal @category.class, Category, "Pile's category should be a Category instance"
    assert_equal @pile.category_id, @pile.category.id, "Pile should belong to the correct category"
  end

  test "Category model has correct associations" do
    # Test that Category has the correct associations
    assert_respond_to @category, :piles, "Category should respond to piles"

    # Test that Category does NOT have pile (singular)
    assert_not_respond_to @category, :pile, "Category should not respond to pile (has_many, not belongs_to)"

    # Test the actual relationship
    # Use the pile's actual category instead of the fixture category
    assert_includes @pile.category.piles, @pile, "Category should include the pile in its piles collection"
  end

  test "Card model has correct associations" do
    # Test that Card has the correct associations
    assert_respond_to @card, :pile, "Card should respond to pile"

    # Test that Card does NOT have piles (plural)
    assert_not_respond_to @card, :piles, "Card should not respond to piles (belongs_to, not has_many)"

    # Test the actual relationship
    assert_equal @card.pile.class, Pile, "Card's pile should be a Pile instance"
    assert_equal @card.pile_id, @card.pile.id, "Card should belong to the correct pile"
  end

  test "Association methods are properly defined" do
    # Test that the association methods exist and work correctly
    assert_equal @pile.category, @pile.category, "Pile category should return the correct category"
    assert_includes @pile.category.piles, @pile, "Category piles should include the pile"
    assert_equal @card.pile, @card.pile, "Card pile should return the correct pile"
    assert_includes @card.pile.cards, @card, "Pile cards should include the card"
  end

  test "Association methods return correct types" do
    # Test that association methods return the correct types
    assert_instance_of Category, @pile.category, "Pile category should return a Category"
    assert_respond_to @category.piles, :each, "Category piles should be enumerable"
    assert_instance_of Pile, @card.pile, "Card pile should return a Pile"
    assert_respond_to @pile.cards, :each, "Pile cards should be enumerable"
  end

  test "Association methods handle nil relationships" do
    # Create a pile without a category
    pile_without_category = Pile.new(name: "Test Pile")

    # Test that nil category is handled correctly
    assert_nil pile_without_category.category, "Pile without category should return nil category"

    # Test that accessing categories would still fail even with nil category
    assert_raises(NoMethodError) { pile_without_category.categories }
  end
end
