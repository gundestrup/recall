# frozen_string_literal: true

require "test_helper"

class CardReviewsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:three)
    @pile = piles(:four)
    @card = cards(:four)
  end

  test "a rating is saved and leads to the next card" do
    sign_in @user
    get learn_path
    assert_select "h2.card-header-title", @card.head
    assert_select "button[name=rating]", 4

    assert_difference [ "UserLearning.count", "CardReview.count" ], 1 do
      rate "good"
    end
    assert_redirected_to learn_path
    assert_response :see_other

    review = CardReview.last
    assert_equal [ @user, @card, 3, "unseen" ], [ review.user, review.card, review.rating, review.state ]
    follow_redirect!
    assert_select "h2.card-header-title", cards(:five).head
  end

  test "sending the same form twice counts once" do
    sign_in @user
    assert_difference "CardReview.count", 1 do
      2.times { rate "easy" }
    end
    assert_redirected_to learn_path
  end

  test "an unknown rating is refused" do
    sign_in @user
    assert_no_difference "CardReview.count" do
      rate "perfect"
    end
    assert_response :unprocessable_content
  end

  test "guests must sign in to rate, and browse the cards on the learn page" do
    assert_no_difference("CardReview.count") { rate "good" }
    assert_redirected_to new_user_session_path

    get learn_path
    assert_response :success
    assert_select "button[name=rating]", 0
    assert_includes response.body, "Card 1 of 2"
  end

  test "a private pile and an unpublished card cannot be rated" do
    sign_in @user
    assert_no_difference "CardReview.count" do
      post category_pile_card_review_path(piles(:six).category, piles(:six), cards(:nine)), params: { rating: "good" }
      assert_redirected_to root_path

      @card.update_column(:published, false)
      rate "good"
      assert_response :not_found
    end
  end

  test "a finished pile says when the next card is due and can still be browsed" do
    sign_in @user
    @pile.cards.each do |card|
      UserLearning.create!(user: @user, card: card, state: :review, stability: 3, difficulty: 5, last_learned_at: Time.current, next_review_at: 3.days.from_now)
    end

    get learn_path
    assert_includes response.body, "You are done with this pile for now."
    assert_includes response.body, "3 days"

    get learn_category_pile_path(@pile.category, @pile, page: 1)
    assert_includes response.body, "Card 1 of 2"
  end

  test "after the daily limit the user can ask for more new cards" do
    @user.preference.update!(cards_per_session: 1)
    sign_in @user
    rate "easy"
    get learn_path
    assert_includes response.body, "1 new card is saved for tomorrow."

    get learn_category_pile_path(@pile.category, @pile, more_new: 1)
    assert_select "h2.card-header-title", cards(:five).head
    assert_select "input[name=more_new][value='1']"
    post category_pile_card_review_path(@pile.category, @pile, cards(:five)), params: { rating: "good", times_studied: 0, more_new: 1 }
    assert_redirected_to learn_category_pile_path(@pile.category, @pile, more_new: 1)
  end

  test "the study page is translated" do
    sign_in @user
    get learn_category_pile_path(@pile.category, @pile, locale: :da)

    assert_select "button[name=rating]", text: /Svært/
    assert_select "button[name=rating]", text: /10 minutter/
  end

  private

  def learn_path = learn_category_pile_path(@pile.category, @pile)

  def rate(rating)
    post category_pile_card_review_path(@pile.category, @pile, @card), params: { rating: rating, times_studied: 0 }
  end
end
