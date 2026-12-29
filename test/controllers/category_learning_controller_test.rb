# frozen_string_literal: true

require "test_helper"

class CategoryLearningControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:three)
    @category = categories(:one)
    @cards = [ cards(:four), cards(:five) ]
  end

  test "guests see the buttons, but must sign in to learn" do
    get category_path(@category)
    assert_select "a[href=?]", learn_category_path(@category), text: "Learn"
    assert_select "a[href=?]", practice_category_path(@category)
    get categories_path
    assert_select "tr a[href=?]", learn_category_path(@category)

    get learn_category_path(@category)
    assert_redirected_to new_user_session_path
  end

  test "ratings are saved and the session stays in the category until it is done" do
    sign_in @user
    2.times do
      get learn_category_path(@category)
      card = @cards.find { |candidate| css_select("h2.card-header-title").text == candidate.head }
      assert_select "input[name=return_to][value=category]"
      assert_difference "CardReview.count", 1 do
        post category_pile_card_review_path(@category, card.pile, card), params: { rating: "easy", times_studied: 0, return_to: "category" }
      end
      assert_redirected_to learn_category_path(@category)
    end

    get learn_category_path(@category)
    assert_includes response.body, "You are done with this category for now."
  end

  test "the category button counts due cards" do
    UserLearning.create!(user: @user, card: @cards.first, state: :review, last_learned_at: 5.days.ago, next_review_at: 1.day.ago)
    sign_in @user

    get category_path(@category)
    assert_select "a[href=?]", learn_category_path(@category), text: "Learn · 1 to review"
  end

  test "asking for more new cards is kept through the rating" do
    @user.preference.update!(cards_per_session: 1)
    sign_in @user
    UserLearning.record_review!(user: @user, card: @cards.first, rating: 4, times_studied: 0)

    get learn_category_path(@category)
    assert_select "a[href=?]", learn_category_path(@category, more_new: 1)
    get learn_category_path(@category, more_new: 1)
    assert_select "h2.card-header-title", @cards.last.head
    post category_pile_card_review_path(@category, @cards.last.pile, @cards.last), params: { rating: "good", times_studied: 0, return_to: "category", more_new: 1 }
    assert_redirected_to learn_category_path(@category, more_new: 1)
  end

  test "anyone can practice all cards, and nothing is saved" do
    heads = [ 1, 2 ].map do |page|
      get practice_category_path(@category, seed: 7, page: page)
      assert_response :success
      assert_select "button[name=rating]", 0
      css_select("h2.card-header-title").text
    end

    assert_equal @cards.map(&:head).sort, heads.sort
    assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]

    sign_in @user
    assert_no_difference([ "CardReview.count", "UserLearning.count" ]) { get practice_category_path(@category) }
  end

  test "an unpublished category is refused" do
    @category.update_column(:published, false)
    sign_in @user

    [ learn_category_path(@category), practice_category_path(@category) ].each do |path|
      get path
      assert_redirected_to root_path
    end
  end
end
