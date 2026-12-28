require "test_helper"

# == Schema Information
#
# Table name: cards
# Database name: primary
#
#  id         :integer          not null, primary key
#  head       :string           not null
#  note       :text
#  position   :integer
#  published  :boolean          default(FALSE), not null
#  slug       :string
#  created_at :datetime
#  updated_at :datetime
#  pile_id    :integer
#
# Indexes
#
#  index_cards_on_head              (head)
#  index_cards_on_pile_id           (pile_id)
#  index_cards_on_pile_id_and_slug  (pile_id,slug) UNIQUE
#  index_cards_on_published         (published)
#  unique_card_head_per_pile        (pile_id, lower(head)) UNIQUE
#
# Foreign Keys
#
#  pile_id  (pile_id => piles.id)
#
class CardTest < ActiveSupport::TestCase
  test "requires a head and a pile" do
    card = Card.new

    assert_not card.valid?
    assert_includes card.errors.attribute_names, :head
    assert_includes card.errors.attribute_names, :pile
  end

  test "uses rich text for question previews" do
    card = Card.new(head: "Question", pile: piles(:one))
    card.front = "<div>Question body</div>"

    assert_equal "Question body", card.content_preview
  end

  test "a head is unique in its pile, whatever the case" do
    pile = piles(:three)
    pile.cards.create!(head: "Æble og Pære", front: "Q")

    [ "Æble og Pære", "ÆBLE OG PÆRE" ].each do |head|
      duplicate = pile.cards.build(head: head, front: "Q")

      assert_not duplicate.valid?, head
      assert duplicate.errors.of_kind?(:head, :taken), head
    end
  end

  test "an old card with a long head can still be moved, published and edited" do
    pile = piles(:three)
    pile.cards.create!(head: "First", front: "Q")
    card = pile.cards.create!(head: "Long", front: "Q", published: true)
    card.update_columns(head: "a" * 250)

    card.reload.toggle_published!
    card.update!(position: :first, front: "New question")

    assert_not card.reload.published?
    assert_equal card, pile.cards.by_position.first
    assert_equal 250, card.head.length
  end

  test "a new head has at most 200 characters" do
    card = piles(:three).cards.build(head: "a" * 201, front: "Q")
    assert_not card.valid?

    card.head = "a" * 200
    assert card.valid?

    card.save!
    assert_not card.update(head: "b" * 201)
  end

  test "the same head may be used in another pile" do
    piles(:three).cards.create!(head: "Shared head", front: "Q")

    assert piles(:four).cards.build(head: "Shared head", front: "Q").valid?
  end

  test "a card can be saved again with its own head" do
    card = piles(:three).cards.create!(head: "Own head", front: "Q")

    assert card.update(head: "OWN HEAD", note: "Changed")
    assert_nothing_raised { card.toggle_published! }
  end
end
