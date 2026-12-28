# frozen_string_literal: true

require "test_helper"

class PracticeDeckTest < ActiveSupport::TestCase
  setup do
    @category = categories(:one)
    10.times { |i| piles(:four).cards.create!(head: "Extra #{i}", front: "Q", back: "A", published: true) }
  end

  test "a seed gives every published card exactly once, in an order that differs between seeds" do
    first = order(1)

    assert_equal piles(:four).cards.published.ids.sort, first.sort
    assert_equal first, order(1)
    assert_not_equal first, order(2)
  end

  test "pages outside the deck and odd seeds are tolerated" do
    assert_equal 12, deck(page: 99).page
    assert_nil deck(page: 99).next_page
    assert_equal 1, deck(page: "x").page
    assert_nil deck(page: -5).previous_page
    assert_not_nil deck(seed: "9" * 500).card
    assert_not_nil deck(seed: "-3").card
  end

  test "a category without public cards gives an empty deck" do
    piles(:four).cards.update_all(published: false)

    assert_equal 0, deck.size
    assert_nil deck.card
  end

  private

  def deck(**options) = PracticeDeck.new(nil, @category, **options)

  def order(seed) = (1..12).map { |page| deck(seed: seed, page: page).card.id }
end
