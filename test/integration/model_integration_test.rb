require "test_helper"

class ModelIntegrationTest < ActionDispatch::IntegrationTest
  def setup
    @admin = users(:one)          # System Administrator
    @user = users(:two)           # Dr. Morten Larsen (Internal Medicine)
    @category = categories(:one)  # Oto-, Rhino-, Laryngologi
    @pile = piles(:one)           # Genoplivning (Genetics) - belongs to admin
    @card = cards(:one)           # HLR (Basic Life Support)
  end

  test "model associations work correctly" do
    # Test Category -> Piles association
    assert_equal 4, @category.piles.count
    assert_includes @category.piles, @pile

    # Test Pile -> Cards association
    assert_equal 2, @pile.cards.count  # Pile has 2 cards from fixtures
    assert_includes @pile.cards, @card

    # Test Pile -> User association
    assert_equal @admin, @pile.user

    # Test Card -> Pile association
    assert_equal @pile, @card.pile
  end

  test "model validations work correctly" do
    # Test Category validations
    valid_category = Category.new(name: "Valid Category", category_type: category_types(:one))
    assert valid_category.valid?

    invalid_category = Category.new(name: "")
    assert_not invalid_category.valid?

    # Test Pile validations
    valid_pile = @category.piles.new(name: "Valid Pile", user: @user)
    assert valid_pile.valid?

    invalid_pile = @category.piles.new(name: "", user: @user)
    assert_not invalid_pile.valid?

    # Test Card validations - head is required and must be unique per pile
    valid_card = @pile.cards.new(head: "Valid Card", position: 10)
    assert valid_card.valid?

    invalid_card = @pile.cards.new(head: "", position: 10)
    assert_not invalid_card.valid?
  end

  test "model scopes work correctly" do
    # Test published scope
    published_pile = @category.piles.create!(name: "Published Pile", user: @user, published: true)
    unpublished_pile = @category.piles.create!(name: "Unpublished Pile", user: @user, published: false)

    assert_includes Category.published, @category
    assert_includes Pile.published, published_pile
    assert_not_includes Pile.published, unpublished_pile
  end

  test "model methods work correctly" do
    # Test Category methods
    assert_equal 4, @category.piles.count
    assert @category.published?

    # Test Pile methods
    assert_equal 2, @pile.cards.count  # Enhanced fixtures have 2 cards
    assert_not @pile.published?  # pile(:one) is not published
    assert_equal @category.name, @pile.category_name

    # Test Card methods
    assert_not @card.published?
  end

  test "model callbacks work correctly" do
    # Test timestamp callbacks
    original_created_at = @category.created_at
    original_updated_at = @category.updated_at

    @category.update!(name: "Updated Category")

    assert @category.updated_at > original_updated_at
    assert_equal @category.created_at, original_created_at
  end

  test "model serialization works correctly" do
    # Test to_json method
    json_data = @category.to_json
    assert json_data.is_a?(String)
    assert_includes json_data, @category.name
    assert_includes json_data, "published"

    # Test as_json method
    json_hash = @category.as_json
    assert json_hash.is_a?(Hash)
    assert_equal @category.name, json_hash["name"]
  end

  test "model relationships cascade correctly" do
    # Test that destroying a category destroys associated piles and cards
    pile_count_before = @category.piles.count
    card_count_before = @category.piles.joins(:cards).count

    @category.destroy

    assert_equal 0, Pile.where(category_id: @category.id).count
    assert_equal 0, Card.where(pile_id: @pile.id).count
  end

  test "model search functionality works" do
    # Test Category search
    results = Category.search_by_name("Oto")
    assert_equal 1, results.count
    assert_equal @category, results.first

    # Test that it returns an ActiveRecord relation
    assert_kind_of ActiveRecord::Relation, results

    # Should be able to chain methods
    assert_respond_to results, :order
    assert_respond_to results, :offset
    assert_respond_to results, :limit
  end

  test "model data integrity works correctly" do
    # Test that data relationships are maintained
    assert_equal @category.id, @pile.category_id
    assert_equal @pile.id, @card.pile_id
    assert_equal @admin.id, @pile.user_id

    # Test that foreign key constraints work
    @category.destroy
    assert_nil Pile.find_by(id: @pile.id)
    assert_nil Card.find_by(id: @card.id)
  end
end
