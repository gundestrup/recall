# frozen_string_literal: true

require "test_helper"

# Someone who takes their own pile off the site must be able to put it back, change it and delete it.
class OwnDraftsTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @category = Category.create!(name: "Drafts", category_type: category_types(:one), published: true)
    @pile = @category.piles.create!(name: "My draft", user: users(:two), published: true)
    @card = @pile.cards.create!(head: "A card", front: "Front", published: true)
  end

  test "an owner unpublishes a pile and publishes it again" do
    sign_in users(:two)

    patch toggle_publish_category_pile_path(@category, @pile)
    assert_not @pile.reload.published?

    patch toggle_publish_category_pile_path(@category, @pile)
    assert_predicate @pile.reload, :published?
  end

  test "an owner changes and deletes an unpublished pile and its cards" do
    @pile.update!(published: false)
    sign_in users(:two)

    patch category_pile_path(@category, @pile), params: { pile: { name: "Still a draft" } }
    assert_equal "Still a draft", @pile.reload.name

    patch category_pile_card_path(@category, @pile, @card), params: { card: { head: "Changed" } }
    assert_equal "Changed", @card.reload.head

    delete category_pile_path(@category, @pile)
    assert_not Pile.exists?(@pile.id)
  end

  test "nobody else but an admin may touch the draft" do
    @pile.update!(published: false)
    sign_in users(:three)

    patch toggle_publish_category_pile_path(@category, @pile)
    delete category_pile_path(@category, @pile)

    assert_not @pile.reload.published?
  end

  test "cards cannot be imported into a draft, and its page does not offer it" do
    @pile.update!(published: false)
    sign_in users(:two)

    get category_pile_path(@category, @pile)
    assert_response :success
    assert_select "form[action$=csv_import]", false

    file = Rack::Test::UploadedFile.new(StringIO.new("head,front\nNew one,x\n"), "text/csv", original_filename: "cards.csv")
    assert_no_difference("Card.count") { post csv_import_category_pile_path(@category, @pile), params: { dump: { file: file } } }
  end

  test "the quick form publishes a card unless the box is cleared" do
    sign_in users(:two)

    get show_add_card_form_category_pile_path(@category, @pile), as: :turbo_stream
    assert_select "input[type=checkbox][name=card_published][checked]"

    post category_pile_cards_path(@category, @pile), as: :turbo_stream,
      params: { card_head: "Shown", card_front: "Front", card_published: "1" }
    post category_pile_cards_path(@category, @pile), as: :turbo_stream, params: { card_head: "Kept back", card_front: "Front" }

    assert_predicate @pile.cards.find_by!(head: "Shown"), :published?
    assert_not @pile.cards.find_by!(head: "Kept back").published?
  end
end
