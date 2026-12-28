# frozen_string_literal: true

require "test_helper"

# The database refuses two cards with the same head in a pile, and two piles with the same name in a category.
# The forms must say so and keep what was typed.
class DuplicateNamesTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:two)
    @category = Category.create!(name: "Duplicate category", category_type: category_types(:one), published: true)
    @pile = @category.piles.create!(name: "First pile", user: @user, published: true)
    @other_pile = @category.piles.create!(name: "Second pile", user: @user, published: true)
    @card = @pile.cards.create!(head: "First card", front: "Q", published: true)
    @other_card = @pile.cards.create!(head: "Second card", front: "Q", published: true)
    sign_in @user
  end

  test "a new card with a head that is taken shows the form again" do
    assert_no_difference("Card.count") do
      post category_pile_cards_path(@category, @pile), params: { card: { head: "FIRST CARD", front: "Typed text" } }
    end

    assert_response :unprocessable_content
    assert_select ".notification.is-danger li", text: "Head has already been taken"
    assert_select "input[name='card[head]'][value=?]", "FIRST CARD"
    assert_includes response.body, "Typed text"
  end

  test "the add-card form on the pile page shows the error in place" do
    assert_no_difference("Card.count") do
      post category_pile_cards_path(@category, @pile, format: :turbo_stream),
        params: { card_head: "First card", card_front: "Typed text" }
    end

    assert_select "turbo-stream[action=replace][target=add-card-target]"
    assert_includes response.body, "Head has already been taken"
    assert_includes response.body, "Typed text"
  end

  test "a card cannot be renamed to a head that is taken" do
    patch category_pile_card_path(@category, @pile, @other_card), params: { card: { head: "First card" } }

    assert_response :unprocessable_content
    assert_select ".notification.is-danger li", text: "Head has already been taken"
    assert_select "form[action=?]", category_pile_card_path(@category, @pile, @other_card)
    assert_equal "Second card", @other_card.reload.head
  end

  test "a new pile with a name that is taken shows the form again" do
    assert_no_difference("Pile.count") do
      post category_piles_path(@category), params: { pile: { name: "first PILE", description: "Typed text", published: true } }
    end

    assert_response :unprocessable_content
    assert_select ".notification.is-danger li", text: "Name has already been taken"
    assert_select "input[name='pile[name]'][value=?]", "first PILE"
    assert_select "textarea", text: "Typed text"
  end

  test "a pile cannot be renamed to a name that is taken" do
    patch category_pile_path(@category, @other_pile), params: { pile: { name: "First pile" } }

    assert_response :unprocessable_content
    assert_select ".notification.is-danger li", text: "Name has already been taken"
    assert_select "form[action=?]", category_pile_path(@category, @other_pile)
    assert_equal "Second pile", @other_pile.reload.name
  end

  test "the error is translated" do
    post category_pile_cards_path(@category, @pile, locale: :da), params: { card: { head: "First card", front: "Q" } }

    assert_response :unprocessable_content
    assert_select ".notification.is-danger li", text: "Overskrift er allerede brugt"
  end
end
