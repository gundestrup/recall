require "test_helper"

# == Schema Information
#
# Table name: piles
# Database name: primary
#
#  id          :integer          not null, primary key
#  cards_count :integer          default(0), not null
#  description :text
#  name        :string           not null
#  popularity  :integer          default(1)
#  published   :boolean          default(FALSE), not null
#  slug        :string
#  created_at  :datetime
#  updated_at  :datetime
#  category_id :integer
#  user_id     :integer          not null
#
# Indexes
#
#  index_piles_on_cards_count       (cards_count)
#  index_piles_on_category_id       (category_id)
#  index_piles_on_name              (name)
#  index_piles_on_published         (published)
#  index_piles_on_user_id           (user_id)
#  index_piles_on_user_id_and_slug  (user_id,slug) UNIQUE
#  unique_pile_name_per_category    (category_id, lower(name)) UNIQUE
#
# Foreign Keys
#
#  category_id  (category_id => categories.id)
#
class PileTest < ActiveSupport::TestCase
  test "requires a name and category" do
    pile = Pile.new

    assert_not pile.valid?
    assert_includes pile.errors.attribute_names, :name
    assert_includes pile.errors.attribute_names, :category
  end

  test "a name is unique in its category, whatever the case" do
    categories(:four).piles.create!(name: "Øre og Næse", user: users(:two))

    [ "Øre og Næse", "ØRE OG NÆSE" ].each do |name|
      duplicate = categories(:four).piles.build(name: name, user: users(:three))

      assert_not duplicate.valid?, name
      assert duplicate.errors.of_kind?(:name, :taken), name
    end
  end

  test "the same name may be used in another category" do
    categories(:four).piles.create!(name: "Shared name", user: users(:two))

    assert categories(:five).piles.build(name: "Shared name", user: users(:two)).valid?
  end

  test "moving a pile takes its cards along in the counts of the categories and their types" do
    old_type = CategoryType.create!(name: "Old type", published: true)
    new_type = CategoryType.create!(name: "New type", published: true)
    old_category = Category.create!(name: "Old category", category_type: old_type)
    new_category = Category.create!(name: "New category", category_type: new_type)
    pile = old_category.piles.create!(name: "Moving pile", user: users(:two))
    staying = old_category.piles.create!(name: "Staying pile", user: users(:two))
    %w[One Two].each { |head| pile.cards.create!(head: head, front: "Q") }
    staying.cards.create!(head: "Three", front: "Q")

    pile.update!(category: new_category)

    [ old_category, old_type, new_category, new_type ].each do |record|
      expected = record.in?([ old_category, old_type ]) ? [ 1, 1 ] : [ 1, 2 ]
      assert_equal expected, record.reload.values_at(:piles_count, :cards_count), record.name
    end
  end

  test "moving a pile within a category type leaves the counts of the type alone" do
    type = CategoryType.create!(name: "Same type", published: true)
    from, to = %w[From To].map { |name| Category.create!(name: name, category_type: type) }
    pile = from.piles.create!(name: "Moving pile", user: users(:two))
    pile.cards.create!(head: "One", front: "Q")

    pile.update!(category: to)

    assert_equal [ 0, 1, 1 ], [ from, to, type ].map { |record| record.reload.cards_count }
  end

  test "deleting a pile after a move leaves no cards in the counts" do
    from, to = %w[From To].map { |name| Category.create!(name: name, category_type: category_types(:one)) }
    pile = from.piles.create!(name: "Moving pile", user: users(:two))
    pile.cards.create!(head: "One", front: "Q")

    pile.update!(category: to)
    pile.destroy!

    assert_equal [ 0, 0 ], [ from, to ].map { |category| category.reload.cards_count }
  end
end
