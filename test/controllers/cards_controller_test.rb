require "test_helper"

class CardsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include Devise::Test::IntegrationHelpers
  include SharedTestHelper

  setup do
    setup_authenticated_user
    setup_test_data
    setup_private_data
  end

  test "authorized user sees cards in the pile" do
    sign_in @user

    get category_pile_cards_path(@category, @pile)

    assert_response :success
    assert_includes response.body, @card.head
    assert_not_includes response.body, @private_card.head
  end

  test "admin sees cards in another user's pile" do
    sign_in @admin

    get category_pile_cards_path(@category, @other_pile)

    assert_response :success
    assert_includes response.body, @other_card.head
  end

  test "authorized user sees a card and its rich text" do
    sign_in @user

    get category_pile_card_path(@category, @pile, @card)

    assert_response :success
    assert_includes response.body, @card.head
    assert_includes response.body, "Test Front Content"
    assert_includes response.body, "Test Back Content"
    assert_select "h1 svg.lucide-sticky-note"
    assert_select "a.card-footer-item svg.lucide-chevron-left"
    assert_select "a.card-footer-item svg.lucide-square-pen"
    assert_select "button.card-footer-item svg.lucide-trash-2"
  end

  test "card page is translated to Danish" do
    sign_in @user

    get category_pile_card_path(@category, @pile, @card, locale: "da")

    assert_response :success
    assert_select "h2", text: "Forside"
    assert_select "h2", text: "Bagside"
    assert_select "a.card-footer-item", text: "Tilbage til bunken"
    assert_select "a.card-footer-item", text: "Rediger"
  end

  test "unauthorized user cannot view another user's private card" do
    sign_in @user

    get category_pile_card_path(@category, @other_pile, @other_card)

    assert_redirected_to root_path
    assert flash[:alert].present?
  end

  test "authorized user can render the new card form" do
    sign_in @user

    get new_category_pile_card_path(@category, @pile)

    assert_response :success
    assert_select "form"
  end

  test "unauthorized user cannot render another user's new card form" do
    sign_in @user

    get new_category_pile_card_path(@category, @other_pile)

    assert_redirected_to root_path
  end

  test "creates a card from nested parameters" do
    sign_in @user

    assert_difference("Card.count") do
      post category_pile_cards_path(@category, @pile), params: {
        card: { head: "Created Card", front: "Question", back: "Answer", position: 1, published: true },
      }
    end

    created = Card.order(:created_at).last
    assert_redirected_to category_pile_path(@category, @pile)
    assert_equal "Created Card", created.head
    assert_equal "Card was successfully created.", flash[:notice]
  end

  test "creates a card from the add-card flat parameters" do
    sign_in @user

    assert_difference("Card.count") do
      post category_pile_cards_path(@category, @pile), params: {
        card_head: "Flat Card",
        card_front: "Question",
        card_back: "Answer",
        card_position: "1",
        card_published: "true",
      }
    end

    assert_redirected_to category_pile_path(@category, @pile)
    assert Card.order(:created_at).last.published?
  end

  test "returns an unprocessable response for invalid card creation" do
    sign_in @user

    assert_no_difference("Card.count") do
      post category_pile_cards_path(@category, @pile), params: {
        card: { head: "", front: "Question", back: "Answer" },
      }
    end

    assert_response :unprocessable_content
  end

  test "creates a card with a Turbo Stream response" do
    sign_in @user

    post category_pile_cards_path(@category, @pile, format: :turbo_stream), params: {
      card: { head: "Turbo Card", front: "Question", back: "Answer", position: 1 },
    }

    assert_response :success
    assert_includes response.media_type, "text/vnd.turbo-stream.html"
  end

  test "updates a card" do
    sign_in @user

    patch category_pile_card_path(@category, @pile, @card), params: {
      card: { head: "Updated Card", front: "Updated Front", back: "Updated Back" },
    }

    assert_redirected_to category_pile_path(@category, @pile)
    assert_equal "Updated Card", @card.reload.head
    assert_equal "Card was successfully updated.", flash[:notice]
  end

  test "owner moves a card up and down with contiguous positions" do
    sign_in @user
    card2 = @pile.cards.create!(head: "Move Card 2", front: "Front 2", back: "Back 2", published: true)
    card3 = @pile.cards.create!(head: "Move Card 3", front: "Front 3", back: "Back 3", published: true)

    patch move_up_category_pile_card_path(@category, @pile, card3)
    assert_response :see_other
    assert_equal [ @card.id, card3.id, card2.id ], @pile.cards.by_position.pluck(:id)
    assert_equal [ 1, 2, 3 ], @pile.cards.by_position.pluck(:position)

    patch move_down_category_pile_card_path(@category, @pile, card3)
    assert_response :see_other
    assert_equal [ @card.id, card2.id, card3.id ], @pile.cards.by_position.pluck(:id)
    assert_equal [ 1, 2, 3 ], @pile.cards.by_position.pluck(:position)
  end

  test "moving a card does not broadcast a row replacement" do
    sign_in @user
    card2 = @pile.cards.create!(head: "Broadcast Move Card", front: "Front 2", back: "Back 2")

    assert_no_enqueued_jobs only: Turbo::Streams::BroadcastJob do
      patch move_up_category_pile_card_path(@category, @pile, card2)
    end
  end

  test "moving the first card up and the last card down leaves the order unchanged" do
    sign_in @user
    card2 = @pile.cards.create!(head: "Boundary Card 2", front: "Front 2", back: "Back 2", published: true)

    patch move_up_category_pile_card_path(@category, @pile, @card)
    assert_response :see_other
    assert_equal [ @card.id, card2.id ], @pile.cards.by_position.pluck(:id)

    patch move_down_category_pile_card_path(@category, @pile, card2)
    assert_response :see_other
    assert_equal [ @card.id, card2.id ], @pile.cards.by_position.pluck(:id)
  end

  test "admin can move another user's card" do
    sign_in @admin
    card2 = @pile.cards.create!(head: "Admin Move Card", front: "Front", back: "Back", published: true)

    patch move_up_category_pile_card_path(@category, @pile, card2)

    assert_response :see_other
    assert_equal [ card2.id, @card.id ], @pile.cards.by_position.pluck(:id)
  end

  test "other users and guests cannot move a card" do
    sign_in @user
    patch move_up_category_pile_card_path(@category, @other_pile, @other_card)
    assert_redirected_to root_path
    assert_equal 1, @other_card.reload.position

    sign_out @user
    patch move_up_category_pile_card_path(@category, @pile, @card)
    assert_redirected_to new_user_session_path
    assert_equal 1, @card.reload.position
  end

  test "unauthorized user cannot update another user's card" do
    sign_in @user

    patch category_pile_card_path(@category, @other_pile, @other_card), params: {
      card: { head: "Not Allowed" },
    }

    assert_redirected_to root_path
    assert_equal "Other Card", @other_card.reload.head
  end

  test "destroys a card" do
    sign_in @user

    assert_difference("Card.count", -1) do
      delete category_pile_card_path(@category, @pile, @card)
    end

    assert_redirected_to category_pile_cards_path(@category, @pile)
    assert_equal "Card was successfully destroyed.", flash[:notice]
  end

  test "toggles publication and supports Turbo Stream responses" do
    sign_in @user

    patch toggle_publish_category_pile_card_path(@category, @pile, @card)
    assert_redirected_to category_pile_card_path(@category, @pile, @card)
    assert_not @card.reload.published?

    patch toggle_publish_category_pile_card_path(@category, @pile, @card, format: :turbo_stream)
    assert_response :success
    assert_includes response.media_type, "text/vnd.turbo-stream.html"
  end

  test "returns not found for a missing card" do
    sign_in @user

    get category_pile_card_path(@category, @pile, 99999)

    assert_response :not_found
  end

  test "index delegates to universal search when search param is present" do
    sign_in @user

    get category_pile_cards_path(@category, @pile), params: { search: @card.head }

    assert_response :success
  end

  test "invalid card creation with turbo stream renders the add-card form" do
    sign_in @user

    post category_pile_cards_path(@category, @pile, format: :turbo_stream), params: {
      card: { head: "", front: "Q", back: "A" },
    }

    assert_response :success
    assert_includes response.media_type, "text/vnd.turbo-stream.html"
  end

  test "invalid card update renders edit with unprocessable entity" do
    sign_in @user

    patch category_pile_card_path(@category, @pile, @card), params: {
      card: { head: "" },
    }

    assert_response :unprocessable_content
  end
end
