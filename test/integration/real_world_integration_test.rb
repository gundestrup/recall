require "test_helper"

require Rails.root.join("db", "seeds", "sample_seeder")

class RealWorldIntegrationTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  self.use_transactional_tests = true

  def setup
    SampleSeeder.run

    # Ensure users have proper Devise attributes for authentication
    User.all.each do |user|
      user.password = "password1234"
      user.password_confirmation = "password1234"
      user.save!(validate: false)
      user.update_columns(confirmed_at: Time.current, sign_in_count: 0, failed_attempts: 0)
    end

    @admin_user = User.find_by(email: "admin@irecall.dk") || User.first
    @regular_user = User.where.not(id: @admin_user.id).first
  end

  test "should handle complete user workflow with real-world data" do
    # Test complete workflow: login -> browse -> search -> learn
    sign_in @regular_user

    # Browse categories with real data
    get categories_path
    assert_response :success
    assert_select ".category-card", minimum: 5

    # Select a real category
    real_category = Category.where(published: true).joins(:piles).merge(Pile.where(published: true)).first
    get category_path(real_category)
    assert_response :success

    # Browse piles in category
    get category_piles_path(real_category)
    assert_response :success
    assert_select "table tbody tr", minimum: 1

    # Test search with real medical terms
    get search_index_path, params: { search: real_category.name.split.first }
    assert_response :success
    assert_select ".search-result, .card, .pile, .category", minimum: 1

    # Test learning workflow if available
    pile_with_cards = Pile.joins(:cards).where(published: true).first
    if pile_with_cards
      get learn_category_pile_path(pile_with_cards.category, pile_with_cards)
      assert_response :success
    end
  end

  test "should handle admin workflow with real-world data management" do
    sign_in @admin_user

    # Admin should see all categories including unpublished
    get categories_path
    assert_response :success

    # Test admin can access unpublished content
    unpublished_category = Category.where(published: false).first
    if unpublished_category
      get category_path(unpublished_category)
      assert_response :success
    end

    # Test admin can manage real piles
    real_pile = Pile.first
    if real_pile
      get edit_category_pile_path(real_pile.category, real_pile)
      assert_response :success
    end

    # Test admin can manage real cards
    real_card = Card.first
    if real_card
      get edit_category_pile_card_path(real_card.pile.category, real_card.pile, real_card)
      assert_response :success
    end
  end

  test "should handle complex search with real-world medical terminology" do
    sign_in @regular_user

    # Test various medical search terms from real data
    search_terms = Card.joins(pile: :category)
                       .where(published: true, piles: { published: true }, categories: { published: true })
                       .limit(10)
                       .map { |card| card.front.to_plain_text.split.first }
                       .compact
                       .select { |term| term.match?(/[[:alnum:]]/) }
                       .uniq

    search_terms.each do |term|
      get search_index_path, params: { search: term }
      assert_response :success

      # Should find relevant results across different content types
      assert_select ".search-result, .card, .pile, .category", minimum: 1
    end
  end

  test "should handle content relationships with real-world data" do
    sign_in @regular_user

    # Test category -> piles -> cards relationships
    real_category = Category.where(published: true).joins(piles: :cards).merge(Pile.where(published: true)).first

    if real_category
      # Category page should show related piles
      get category_path(real_category)
      assert_response :success
      assert_select "table tbody tr", minimum: 1

      # Pile page should show related cards
      real_pile = real_category.piles.where(published: true).joins(:cards).first
      if real_pile
        get category_pile_path(real_category, real_pile)
        assert_response :success
        assert_select ".card-content, ##{real_pile.cards_list_id}", minimum: 1

        # Card page should show full content
        real_card = real_pile.cards.first
        if real_card
          get category_pile_card_path(real_category, real_pile, real_card)
          assert_response :success
          assert_select ".card-content", minimum: 1
        end
      end
    end
  end

  test "should handle user permissions with real-world access control" do
    # Test guest access (unauthenticated)
    get categories_path
    assert_response :success

    # Test regular user access
    sign_in @regular_user
    get categories_path
    assert_response :success

    # Test admin access
    sign_out @regular_user
    sign_in @admin_user
    get categories_path
    assert_response :success

    # Test access to unpublished content
    unpublished_content = Category.where(published: false).first
    if unpublished_content
      # Guest should be redirected
      sign_out @admin_user
      get category_path(unpublished_content)
      assert_redirected_to new_user_session_path

      # Regular user should be redirected
      sign_in @regular_user
      get category_path(unpublished_content)
      assert_response :redirect # Should redirect or show unauthorized

      # Admin should access
      sign_out @regular_user
      sign_in @admin_user
      get category_path(unpublished_content)
      assert_response :success
    end
  end

  test "should handle rich text content with real-world Action Text" do
    sign_in @regular_user

    # Find cards with rich text content
    cards_with_content = Card.joins(:rich_text_front).limit(5)

    cards_with_content.each do |card|
      get category_pile_card_path(card.pile.category, card.pile, card)
      assert_response :success

      # Should render rich text content
      assert_select ".card-content", minimum: 1
      assert_select ".trix-content", minimum: 1
    end
  end

  test "should handle pagination with real-world dataset sizes" do
    sign_in @regular_user

    # Find categories with substantial data
    large_categories = Category.joins(:piles).group('categories.id').having('COUNT(piles.id) > 10')

    large_categories.each do |category|
      # Test pagination through piles
      get category_piles_path(category, page: 1)
      assert_response :success

      # Should have pagination controls if data is large enough
      if category.piles.count > 20
        assert_select ".pagination", minimum: 1
      end
    end

    # Find piles with substantial card data
    large_piles = Pile.joins(:cards).group('piles.id').having('COUNT(cards.id) > 20')

    large_piles.each do |pile|
      # Test pagination through cards
      get category_pile_cards_path(pile.category, pile, page: 1)
      assert_response :success

      # Should have pagination controls if data is large enough
      if pile.cards.count > 20
        assert_select ".pagination", minimum: 1
      end
    end
  end

  test "should handle international characters from real-world data"   do
    sign_in @regular_user

    # Test content with international characters (medical terms often have them)
    international_terms = [ "æ", "ø", "å", "é", "ü", "ñ", "ç" ]

    international_terms.each do |char|
      get search_index_path, params: { search: char }
      assert_response :success

      # Should handle international characters without errors
      assert_no_match %r{error}i, response.body.downcase
    end
  end

  test "should handle data integrity with real-world relationships" do
    sign_in @regular_user

    # Test that all relationships are intact
    categories = Category.where(published: true).includes(:piles, :category_type).limit(10)

    categories.each do |category|
      get category_path(category)
      assert_response :success

      # Should not have broken relationships
      assert_no_match %r{error}i, response.body.downcase
      assert_no_match %r{nil}i, response.body.downcase if category.piles.any?
    end

    # Test pile relationships
    piles = Pile.where(published: true).includes(:category, :user, :cards).limit(10)

    piles.each do |pile|
      get category_pile_path(pile.category, pile)
      assert_response :success

      # Should not have broken relationships
      assert_no_match %r{error}i, response.body.downcase
    end
  end

  test "should handle concurrent user interactions with real-world data" do
    threads = []
    results = []
    mutex = Mutex.new

    # Pre-compute paths outside threads since integration test helpers are thread-local
    categories_url = categories_path
    category_urls = 3.times.map do |i|
      category = Category.offset(i).first
      {
        category: category,
        index: categories_url,
        show: category_path(category),
        pile: category.piles.any? ? category_pile_path(category, category.piles.first) : nil,
        card: (category.piles.any? && category.piles.first.cards.any?) ?
          category_pile_card_path(category, category.piles.first, category.piles.first.cards.first) : nil,
      }
    end

    # Simulate multiple users interacting with different real-world content
    3.times do |i|
      threads << Thread.new do
        user = User.offset(i).first
        urls = category_urls[i]

        # Simulate user browsing different content
        mutex.synchronize do
          get urls[:index]
          get urls[:show]
          get urls[:pile] if urls[:pile]
          get urls[:card] if urls[:card]
        end

        mutex.synchronize do
          results << {
            thread_id: i,
            user_id: user.id,
            category_id: urls[:category].id,
            success: response.successful?,
          }
        end
      end
    end

    threads.each(&:join)

    # All concurrent interactions should succeed
    assert results.all? { |r| r[:success] }, "Some concurrent interactions failed"
  end
end
