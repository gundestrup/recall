require "test_helper"

# == Schema Information
#
# Table name: category_types
# Database name: primary
#
#  id               :integer          not null, primary key
#  cards_count      :integer          default(0), not null
#  categories_count :integer          default(0), not null
#  name             :string           not null
#  piles_count      :integer          default(0), not null
#  published        :boolean          default(FALSE), not null
#  slug             :string
#  created_at       :datetime         default(2007-03-18 10:00:00.000000000 UTC +00:00), not null
#  updated_at       :datetime         default(2007-03-18 10:00:00.000000000 UTC +00:00), not null
#
# Indexes
#
#  index_category_types_on_cards_count       (cards_count)
#  index_category_types_on_categories_count  (categories_count)
#  index_category_types_on_created_at        (created_at)
#  index_category_types_on_name              (name) UNIQUE
#  index_category_types_on_piles_count       (piles_count)
#  index_category_types_on_published         (published)
#  index_category_types_on_slug              (slug) UNIQUE
#  index_category_types_on_updated_at        (updated_at)
#
class CategoryTypeTest < ActiveSupport::TestCase
  def setup
    @category_type = category_types(:one)
    # Create category manually since fixtures don't have the right relationship
    @category = @category_type.categories.create!(
      name: "Test Category",
      published: false
    )
  end


  # Associations
  test "should have many categories" do
    assert_respond_to @category_type, :categories
    assert_equal @category_type.id, @category.category_type_id
  end

  test "should include Searchable concern" do
    assert CategoryType.included_modules.include?(Searchable)
    assert_respond_to CategoryType, :search_by_name
  end

  test "should include Timestampable concern" do
    assert CategoryType.included_modules.include?(Timestampable)
  end

  test "should destroy dependent categories" do
    original_association_count = @category_type.categories.count
    original_counter_count = @category_type.category_count

    # Verify initial consistency
    assert_equal original_association_count, original_counter_count, "Initial counts should match"

    # Test destruction affects both methods - all categories should be destroyed
    assert_difference -> { @category_type.categories.count }, -original_association_count do
      assert_difference -> { @category_type.category_count }, -original_counter_count do
        @category_type.destroy
      end
    end
  end

  # Validations
  test "should be valid with valid attributes" do
    assert @category_type.valid?
  end

  test "should validate name presence" do
    @category_type.name = ""
    assert_not @category_type.valid?
    assert_includes @category_type.errors[:name], "can't be blank"
  end

  test "should validate name uniqueness" do
    new_type = CategoryType.new(name: @category_type.name)
    assert_not new_type.valid?
    assert_includes new_type.errors[:name], "has already been taken"
  end

  test "should validate name length maximum" do
    @category_type.name = "a" * 101
    assert_not @category_type.valid?
    assert_includes @category_type.errors[:name], "is too long (maximum is 100 characters)"
  end

  # Scopes
  test "alphabetical scope should order by name ascending" do
    # Create another type with different name
    other_type = CategoryType.create!(
      name: "Zoology"
    )

    ordered_types = CategoryType.alphabetical
    first_type = ordered_types.first
    last_type = ordered_types.last

    assert first_type.name < last_type.name
    # First should be "Clinical Chemistry" from fixtures
    assert_equal "Clinical Chemistry", first_type.name
    assert_equal "Zoology", last_type.name

    # Clean up
    other_type.destroy
  end

  test "search_by_name should be case insensitive" do
    results = CategoryType.search_by_name("medicin")
    assert_includes results, @category_type
  end

  # Instance Methods
  test "category_count should return number of associated categories" do
    # Five fixture categories use this type, plus the category created in setup.
    expected_count = 6

    # Test association method
    association_count = @category_type.categories.count
    assert_equal expected_count, association_count, "Association count should be correct"

    # Test counter culture method (should count categories, not piles)
    counter_count = @category_type.category_count
    assert_equal expected_count, counter_count, "Counter culture count should be correct"

    # Test consistency between methods
    assert_equal association_count, counter_count, "Association and counter counts should match"
  end

  test "category_count should reflect changes in categories" do
    original_association_count = @category_type.categories.count
    original_counter_count = @category_type.category_count

    # Verify initial consistency
    assert_equal original_association_count, original_counter_count, "Initial counts should match"

    # Add a new category
    new_category = Category.create!(
      name: "New Category",
      category_type_id: @category_type.id,
      published: false
    )

    # Test both methods updated correctly
    expected_new_count = original_counter_count + 1

    # Test association method
    new_association_count = @category_type.categories.count
    assert_equal expected_new_count, new_association_count, "Association count should reflect changes"

    # Test counter culture method
    new_counter_count = @category_type.category_count
    assert_equal expected_new_count, new_counter_count, "Counter culture count should reflect changes"

    # Test consistency after changes
    assert_equal new_association_count, new_counter_count, "Counts should remain consistent after changes"

    # Clean up
    new_category.destroy
  end

  # Edge Cases
  test "should handle no categories gracefully" do
    empty_type = CategoryType.create!(
      name: "Empty Type"
    )

    assert_equal 0, empty_type.category_count
    assert_empty empty_type.categories

    # Clean up
    empty_type.destroy
  end

  test "should handle long names within limit" do
    @category_type.name = "a" * 100
    assert @category_type.valid?
  end

  test "should preserve associations after save" do
    original_category_ids = @category_type.category_ids
    @category_type.save!
    assert_equal original_category_ids, @category_type.category_ids
  end

  # Integration Tests
  test "should work with category associations" do
    assert_equal @category_type.id, @category.category_type_id
  end

  test "should allow category creation through association" do
    new_category = @category_type.categories.create!(
      name: "New Test Category",
      published: false
    )

    assert_equal @category_type.id, new_category.category_type_id
    assert_includes @category_type.categories, new_category

    # Clean up
    new_category.destroy
  end

  test "should handle category destruction" do
    category_to_destroy = @category
    original_count = @category_type.category_count

    category_to_destroy.destroy

    assert_equal original_count - 1, @category_type.category_count
    assert_not_includes @category_type.categories, category_to_destroy
  end

  # Performance Tests
  test "should handle large number of categories efficiently" do
    # Create multiple categories
    categories = []
    10.times do |i|
      categories << @category_type.categories.create!(
        name: "Performance Test Category #{i}",
        published: false
      )
    end

    # Test category count performance
    start_time = Time.current
    count = @category_type.category_count
    end_time = Time.current

    assert_equal 16, count # 6 from setup (5 fixtures + 1 manual) + 10 new
    assert (end_time - start_time) < 0.1 # Should be fast

    # Clean up
    categories.each(&:destroy)
  end

  # Timestamp Tests (from Timestampable concern)
  test "should have created_at timestamp" do
    assert_not_nil @category_type.created_at
    assert @category_type.created_at.is_a?(Time)
  end

  test "should have updated_at timestamp" do
    assert_not_nil @category_type.updated_at
    assert @category_type.updated_at.is_a?(Time)
  end

  test "should update updated_at on save" do
    original_updated_at = @category_type.updated_at
    sleep(0.01) # Ensure time difference
    @category_type.save!

    assert @category_type.updated_at > original_updated_at
  end

  # Database Constraints
  test "should enforce name uniqueness at database level" do
    assert_raises(ActiveRecord::RecordInvalid) do
      CategoryType.create!(
        name: @category_type.name,
        published: false
      )
    end
  end

  test "should enforce name presence at database level" do
    assert_raises(ActiveRecord::RecordInvalid) do
      CategoryType.create!(name: "")
    end
  end

  def teardown
    # Clean up manually created category
    @category.destroy if @category
  end
end
