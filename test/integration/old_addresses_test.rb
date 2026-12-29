# frozen_string_literal: true

require "test_helper"

# Bookmarks and links to the old site must lead to the same content on this one.
class OldAddressesTest < ActionDispatch::IntegrationTest
  test "pages of the old site lead to the same pile, card and category" do
    pile = piles(:one)
    card = cards(:one)
    category = categories(:one)

    { "/piles/show/#{pile.id}" => "/piles/#{pile.id}",
      "/piles/learn/#{pile.id}" => "/piles/#{pile.id}",
      "/cards/show/#{card.id}" => "/cards/#{card.id}",
      "/categories/show/#{category.id}" => "/categories/#{category.id}" }.each do |old, new|
      get old
      assert_redirected_to new, old
      assert_equal 301, response.status
      follow_redirect!
      # The short address of a pile leads on to the one with its category.
      follow_redirect! if response.redirect?
      assert_response :success, old
    end
  end

  test "an old address keeps its record when another one is named with that number" do
    pile = piles(:four)
    old_card = pile.cards.create!(head: "The old card", front: "Front", published: true)
    numbered = pile.cards.create!(head: "Numbered", front: "Front", published: true)
    numbered.update_columns(slug: old_card.id.to_s) # as cards from before got it

    get "/cards/#{old_card.id}"
    assert_select "h1", /The old card/

    get category_pile_card_path(pile.category, pile, numbered)
    assert_select "h1", /Numbered/
  end

  test "a name that is only a number does not become an address of numbers" do
    assert_equal "category-1984", Category.create!(name: "1984", category_type: category_types(:one)).slug
    assert_equal "card-1984", piles(:four).cards.create!(head: "1984", front: "Front").slug
    assert_equal "heart-2", piles(:four).cards.create!(head: "Heart 2", front: "Front").slug
  end

  test "the old feeds lead to the new ones" do
    { "/piles/feed.rss" => "/feeds/global.rss",
      "/categories/show/#{categories(:one).id}.rss" => "/feeds/category/#{categories(:one).id}.rss" }.each do |old, new|
      get old
      assert_redirected_to new, old
      follow_redirect!
      assert_response :success, old
      assert_equal "application/rss+xml", response.media_type
    end
  end

  test "an old user page leads to the new one" do
    get "/accounts/user/#{users(:one).id}"

    assert_redirected_to "/users/#{users(:one).id}"
  end
end
