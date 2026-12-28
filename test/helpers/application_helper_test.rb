require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  setup do
    @category = categories(:one)
    @pile = piles(:one)
  end

  test "category_pile_cards_path generates correct path" do
    path = category_pile_cards_path(@category, @pile)
    assert_includes path, "/categories/#{@category.id}/piles/#{@pile.id}/cards"
  end

  test "category_pile_cards_path includes query parameter" do
    path = category_pile_cards_path(@category, @pile, q: "test")
    assert_includes path, "?q=test"
  end

  test "category_pile_cards_path escapes query parameter" do
    path = category_pile_cards_path(@category, @pile, q: "hello world & more")
    assert_equal "/categories/#{@category.id}/piles/#{@pile.id}/cards?q=hello+world+%26+more", path
  end
end
