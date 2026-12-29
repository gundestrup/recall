# frozen_string_literal: true

require "application_system_test_case"

class HybridSeedsSystemTest < ApplicationSystemTestCase
  test "system tests have isolated fixture data" do
    assert_operator User.count, :>, 0
    assert_operator Category.count, :>, 0
    assert_operator Pile.count, :>, 0
    assert_operator Card.count, :>, 0
    assert_operator Role.count, :>=, 2
    assert_operator UserRole.count, :>, 0
  end

  test "seeds data has proper relationships" do
    # Verify that the loaded data has proper relationships
    user = User.first
    assert_not_nil user, "Should have users loaded"

    category = Category.first
    assert_not_nil category, "Should have categories loaded"
    assert_not_nil category.category_type_id, "Category should have category type"

    pile = Pile.first
    assert_not_nil pile, "Should have piles loaded"
    assert_not_nil pile.user_id, "Pile should have user"
    assert_not_nil pile.category_id, "Pile should have category"

    card = Card.first
    assert_not_nil card, "Should have cards loaded"
    assert_not_nil card.pile_id, "Card should have pile"
  end
end
