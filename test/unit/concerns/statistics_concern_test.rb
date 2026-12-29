require "test_helper"

class StatisticsConcernTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @category = categories(:one)
    @base_categories = Category.count
    @base_piles = Pile.count
    @base_cards = Card.count

    @popular_pile = @category.piles.create!(name: "Statistics Popular", user: @user, popularity: 10, published: true)
    @regular_pile = @category.piles.create!(name: "Statistics Regular", user: @user, popularity: 5, published: true)
    @unpopular_pile = @category.piles.create!(name: "Statistics Unpopular", user: @user, popularity: 1, published: true)
    @popular_pile.cards.create!(head: "Statistics card 1", front: "Question", back: "Answer", position: 1, published: true)
    @popular_pile.cards.create!(head: "Statistics card 2", front: "Question", back: "Answer", position: 2, published: true)
    @regular_pile.cards.create!(head: "Statistics card 3", front: "Question", back: "Answer", position: 1, published: true)
  end

  test "basic_statistics reports persisted record counts" do
    stats = ApplicationRecord.basic_statistics

    assert_equal @base_categories, stats[:total_categories]
    assert_equal @base_piles + 3, stats[:total_piles]
    assert_equal @base_cards + 3, stats[:total_cards]
    assert_equal User.count, stats[:total_users]
  end

  test "detailed_statistics returns persisted data in each result" do
    User.create!(email: "false.sign.up@example.com", name: "Not confirmed", title: "x", password: "a-long-password")
    stats = ApplicationRecord.detailed_statistics

    guest = Ability.new(nil)
    assert_equal [ Category, Pile, Card ].map { |model| model.accessible_by(guest).count },
      stats.values_at(:total_categories, :total_piles, :total_cards)
    assert_equal User.where.not(confirmed_at: nil).count, stats[:total_users]
    assert_includes stats[:popular_piles], @popular_pile
    assert_includes stats[:recent_piles], @popular_pile
    assert_includes stats[:recent_cards], @popular_pile.cards.first
    assert_includes stats[:updated_cards], @popular_pile.cards.first
    assert stats[:top_card_creators].any? { |entry| entry[:user] == @user }
    assert stats[:top_pile_creators].any? { |entry| entry[:user] == @user }
  end

  test "frontpage_statistics returns popular and recent persisted piles" do
    stats = ApplicationRecord.frontpage_statistics

    assert_includes stats[:popular_piles], @popular_pile
    assert_includes stats[:recent_piles], @popular_pile
  end

  test "statistics collections are empty when persisted source data is empty" do
    UserLearning.delete_all
    Card.delete_all
    Pile.delete_all
    Category.delete_all

    assert_equal 0, ApplicationRecord.basic_statistics[:total_categories]
    assert_equal 0, ApplicationRecord.basic_statistics[:total_piles]
    assert_equal 0, ApplicationRecord.basic_statistics[:total_cards]
    assert_empty ApplicationRecord.frontpage_statistics[:popular_piles]
    assert_empty ApplicationRecord.frontpage_statistics[:recent_piles]
  end
end
