# frozen_string_literal: true

require "test_helper"

# Turbo fetches a link when the pointer rests on it. These addresses change something, so they must opt out.
class TurboPrefetchTest < ActionDispatch::IntegrationTest
  test "links to the learn page of a pile, which count a use, are not fetched in advance" do
    pile = piles(:three)
    get category_pile_path(pile.category, pile)

    assert_select "a[href='#{learn_category_pile_path(pile.category, pile)}'][data-turbo-prefetch=false]"

    get learn_category_pile_path(pile.category, pile)
    assert_select "[data-turbo-prefetch=false] a[href*='#{learn_category_pile_path(pile.category, pile)}']"
  end

  test "language links, which save the choice, are not fetched in advance" do
    get root_path

    assert_select "a[hreflang]"
    assert_select "a[hreflang]:not([data-turbo-prefetch=false])", count: 0
  end
end
