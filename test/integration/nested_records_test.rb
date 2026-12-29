# frozen_string_literal: true

require "test_helper"

# The address of a pile or card names its parents. A record is only shown below its own parents, and the name of a
# category or pile a visitor may not read never appears on the page.
class NestedRecordsTest < ActionDispatch::IntegrationTest
  setup do
    @pile = piles(:three)
    @category = @pile.category
    @card = @pile.cards.create!(head: "Same head", front: "First pile", published: true)
    @hidden = Category.create!(name: "Hidden category", category_type: @category.category_type, published: false)
  end

  test "records are found below their own parents" do
    [ category_piles_path(@category), category_pile_path(@category, @pile), learn_category_pile_path(@category, @pile),
      category_pile_cards_path(@category, @pile), category_pile_card_path(@category, @pile, @card) ].each do |path|
      get path
      assert_response :success, path
    end
  end

  test "a pile is not shown below another category" do
    [ category_pile_path(@hidden, @pile), learn_category_pile_path(@hidden, @pile),
      category_pile_cards_path(@hidden, @pile), category_pile_card_path(@hidden, @pile, @card) ].each do |path|
      get path
      assert_response :not_found, path
      assert_not_includes response.body, @hidden.name, path
    end
  end

  test "a card is not shown below another pile" do
    get category_pile_card_path(piles(:four).category, piles(:four), @card)

    assert_response :not_found
  end

  test "the pile list of an unpublished category does not give away its name" do
    get category_piles_path(@hidden)

    assert_redirected_to new_user_session_path
  end

  test "two cards with the same slug in different piles are each found in their own pile" do
    twin = piles(:four).cards.create!(head: "Same head", front: "Second pile", published: true)
    twin.update_columns(slug: @card.slug)

    get category_pile_card_path(@category, @pile, @card)
    assert_select ".trix-content", text: "First pile"

    get category_pile_card_path(piles(:four).category, piles(:four), twin)
    assert_select ".trix-content", text: "Second pile"
  end

  test "a missing record shows the error page in the visitor's language" do
    get category_pile_path(@category, "no-such-pile"), headers: { "Accept-Language" => "da" }

    assert_response :not_found
    assert_select "h1", text: I18n.t("info.error404.heading", locale: :da)
    assert_select "a[href='#{search_index_path}']"
  end
end
