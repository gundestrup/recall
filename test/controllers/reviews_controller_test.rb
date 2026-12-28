# frozen_string_literal: true

require "test_helper"

class ReviewsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:three)
    @card = cards(:four)
    @other = cards(:three)
  end

  test "guests must sign in" do
    get review_path
    assert_redirected_to new_user_session_path
  end

  test "due cards from every pile come one after the other, without new cards" do
    make_due @card, 2.days.ago
    make_due @other, 1.day.ago
    sign_in @user

    get review_path
    assert_select "h2.card-header-title", @card.head
    rate @card, return_to: "review"
    assert_redirected_to review_path

    follow_redirect!
    assert_select "h2.card-header-title", @other.head
    rate @other, return_to: "review"

    follow_redirect!
    assert_select "h2.card-header-title", 0
    assert_includes response.body, "You have no more cards to review right now."
  end

  test "cards that are no longer public are skipped" do
    make_due @card, 1.day.ago
    @card.pile.category.update_column(:published, false)
    sign_in @user

    get review_path
    assert_select "h2.card-header-title", 0
  end

  test "the learn button on a pile shows how many cards are waiting" do
    path = category_pile_path(@card.pile.category, @card.pile)
    get path
    assert_select "a.button", text: "Learn"

    make_due @card, 1.day.ago
    sign_in @user
    get path
    assert_select "a.button", text: "Learn · 1 to review"
  end

  test "only the user sees their own learning on the profile page" do
    make_due @card, 1.day.ago
    sign_in @user
    get user_path(@user)
    assert_select "#learning td a", text: /#{@card.pile.name}/
    assert_select "#learning a[href=?]", review_path

    sign_in users(:two)
    get user_path(@user)
    assert_response :success
    assert_select "#learning", 0
  end

  private

  def make_due(card, time)
    UserLearning.create!(user: @user, card: card, state: :review, stability: 3, difficulty: 5, times_studied: 1,
                         last_learned_at: 5.days.ago, next_review_at: time)
  end

  def rate(card, **params)
    post category_pile_card_review_path(card.pile.category, card.pile, card), params: { rating: "good", times_studied: 1, **params }
  end
end
