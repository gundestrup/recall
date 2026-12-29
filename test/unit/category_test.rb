require "test_helper"

# == Schema Information
#
# Table name: categories
# Database name: primary
#
#  id               :integer          not null, primary key
#  cards_count      :integer          default(0), not null
#  name             :string           not null
#  piles_count      :integer          default(0), not null
#  published        :boolean          default(FALSE), not null
#  slug             :string
#  created_at       :datetime         default(2007-03-18 10:00:00.000000000 UTC +00:00), not null
#  updated_at       :datetime         default(2007-03-18 10:00:00.000000000 UTC +00:00), not null
#  category_type_id :integer
#
# Indexes
#
#  index_categories_on_cards_count                (cards_count)
#  index_categories_on_category_type_id           (category_type_id)
#  index_categories_on_category_type_id_and_slug  (category_type_id,slug) UNIQUE
#  index_categories_on_created_at                 (created_at)
#  index_categories_on_name                       (name)
#  index_categories_on_piles_count                (piles_count)
#  index_categories_on_published                  (published)
#  index_categories_on_updated_at                 (updated_at)
#
# Foreign Keys
#
#  category_type_id  (category_type_id => category_types.id)
#
class CategoryTest < ActiveSupport::TestCase
  test "requires a name and category type" do
    category = Category.new

    assert_not category.valid?
    assert_includes category.errors.attribute_names, :name
    assert_includes category.errors.attribute_names, :category_type
  end

  test "moving a category takes its piles and cards along in the counts of the types" do
    old_type, new_type = [ "Old type", "New type" ].map { |name| CategoryType.create!(name: name, published: true) }
    category = Category.create!(name: "Moving category", category_type: old_type)
    pile = category.piles.create!(name: "Pile", user: users(:two))
    %w[One Two].each { |head| pile.cards.create!(head: head, front: "Q") }

    category.update!(category_type: new_type)

    assert_equal [ 0, 0, 0 ], old_type.reload.values_at(:categories_count, :piles_count, :cards_count)
    assert_equal [ 1, 1, 2 ], new_type.reload.values_at(:categories_count, :piles_count, :cards_count)
  end
end
