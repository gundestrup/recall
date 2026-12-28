require "test_helper"

class SearchableTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @category = categories(:one)
    @pile = @category.piles.create!(name: "Searchable Test Pile", user: @user)
  end

  test "blank text finds nothing" do
    [ "", nil, "   ", "%_-" ].each do |text|
      assert_empty Category.search_by_name(text), text.inspect
      assert_empty Pile.search_by_content(text), text.inspect
    end
  end

  test "a word matches the start of a word in any case" do
    matching = Category.create!(name: "Ruby Programming", category_type: @category.category_type)
    other = Category.create!(name: "Python Guide", category_type: @category.category_type)

    assert_equal [ matching.id ], Category.search_by_name("program").pluck(:id)
    assert_equal [ matching.id ], Category.search_by_name("RUBY prog").pluck(:id)
    assert_equal [ other.id ], Category.search_by_name("python").pluck(:id)
    assert_empty Category.search_by_name("ruby guide"), "every word must match"
  end

  test "the case of Danish letters does not matter" do
    category = Category.create!(name: "Øjenlæge", category_type: @category.category_type)

    [ "øjen", "ØJEN", "øjenlæ" ].each { |text| assert_equal [ category.id ], Category.search_by_name(text).pluck(:id), text }
  end

  test "a search can be narrowed to some of the fields" do
    by_name = @category.piles.create!(name: "Kardiologi", description: "Other text", user: @user)
    by_description = @category.piles.create!(name: "Other name", description: "About kardiologi", user: @user)

    assert_equal [ by_name, by_description ].map(&:id).sort, Pile.search_by_content("kardiologi").pluck(:id).sort
    assert_equal [ by_name.id ], Pile.search_by_name("kardiologi").pluck(:id)
    assert_equal [ by_description.id ], Pile.search_text("kardiologi", :description).pluck(:id)
  end

  test "the front and the back of a card are searched separately" do
    front = @pile.cards.create!(head: "One", front: "The mitochondria is the powerhouse")
    back = @pile.cards.create!(head: "Two", back: "Photosynthesis uses sunlight")

    assert_equal [ front.id ], Card.search_by_rich_text("mitochondria powerhouse", :front).pluck(:id)
    assert_empty Card.search_by_rich_text("mitochondria", :back)
    assert_equal [ back.id ], Card.search_by_rich_text("photosynthesis").pluck(:id)
  end

  test "text that looks like SQL or a search operator is ordinary text" do
    assert_empty Category.search_by_name("' OR 1=1 --")
    assert_nothing_raised { Category.search_by_name('name:"a* OR NEAR(').to_a }
  end
end
