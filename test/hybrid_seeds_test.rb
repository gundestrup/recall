# frozen_string_literal: true

require "test_helper"

class HybridSeedsTest < ActiveSupport::TestCase
  # Test that our hybrid approach works correctly

  test "unit tests use fixtures (minimal data)" do
    # This is a unit test, so it should use fixtures
    # Verify we have fixture data loaded
    assert User.count >= 2, "Should have at least 2 users from fixtures"
    assert Category.count >= 1, "Should have at least 1 category from fixtures"
    assert Card.count >= 1, "Should have at least 1 card from fixtures"

    # Verify specific fixture data
    admin = users(:one)
    assert_not_nil admin, "Should have admin user from fixtures"
    assert admin.admin?, "Admin user should be admin"
  end

  test "sample seed data is available for integration tests" do
    seeds_dir = Rails.root.join("db", "seeds", "sample")

    %w[users roles user_roles category_types categories piles cards action_text_rich_texts].each do |table|
      assert_path_exists seeds_dir.join("#{table}.yml")
    end
  end

  test "fixtures loaded successfully with correct data" do
    # Verify fixtures are loaded and have correct relationships
    assert_equal 3, User.count, "Should have the three users defined in fixtures"

    # Check category types
    assert CategoryType.count >= 1, "Should have category types"

    # Check categories reference category types correctly
    category = Category.first
    assert_not_nil category, "Should have at least one category"
    assert_not_nil category.category_type_id, "Category should have category_type_id"

    # Check piles reference users and categories
    pile = Pile.first
    if pile
      assert_not_nil pile.user_id, "Pile should have user_id"
      assert_not_nil pile.category_id, "Pile should have category_id"
    end

    # Check cards reference piles
    card = Card.first
    if card
      assert_not_nil card.pile_id, "Card should have pile_id"
    end
  end
end
