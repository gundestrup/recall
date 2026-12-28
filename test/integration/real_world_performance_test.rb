require "test_helper"
require Rails.root.join("db", "seeds", "sample_seeder")

class RealWorldPerformanceTest < ActionDispatch::IntegrationTest
  # Wall-clock limits are meaningless on a busy machine or beside parallel workers, so these run only on request:
  #   PERFORMANCE_TESTS=1 PARALLEL_WORKERS=1 FILE=old-site.sqlite bin/rails test test/integration/*performance_test.rb
  setup do
    skip "Set PERFORMANCE_TESTS=1 (and PARALLEL_WORKERS=1) to run timing tests" unless ENV["PERFORMANCE_TESTS"] == "1"
    skip "Set FILE to a copy of the old site's database" if ENV["FILE"].blank?
  end

  include Devise::Test::IntegrationHelpers

  self.use_transactional_tests = true

  def setup
    # Load real-world seed data for performance testing
    SampleSeeder.clear
    OldSiteImport.call(File.expand_path(ENV.fetch("FILE")))

    # Ensure users have proper Devise attributes for authentication
    User.all.each do |user|
      user.password = "password1234"
      user.password_confirmation = "password1234"
      user.update_columns(
        encrypted_password: user.encrypted_password,
        confirmed_at: Time.current,
        sign_in_count: 0,
        failed_attempts: 0
      )
    end

    @user = User.find_by(email: "admin@irecall.dk") || User.first
    sign_in @user
  end

  test "should handle real-world dataset performance with 1,364+ cards" do
    # Verify we have real-world data
    assert Card.count > 1000, "Should have real-world card dataset"
    assert Category.count > 10, "Should have real-world categories"
    assert User.count > 50, "Should have real-world users"

    # Test category index performance with real data
    start_time = Time.now
    get categories_path
    end_time = Time.now

    assert_response :success
    assert (end_time - start_time) < 2.0, "Category index too slow with real data: #{end_time - start_time}s"
  end

  test "should efficiently load piles with real-world card counts" do
    # Find a category with substantial real data
    category_with_piles = Category.joins(:piles).group('categories.id').having('COUNT(piles.id) > 5').first

    if category_with_piles
      start_time = Time.now
      get category_path(category_with_piles)
      end_time = Time.now

      assert_response :success
      assert (end_time - start_time) < 3.0, "Category with piles too slow: #{end_time - start_time}s"

      # Verify piles are loaded efficiently
      assert_select "table tbody tr[id^='pile_']", minimum: 1
    end
  end

  test "should handle real-world card loading with Action Text content" do
    # Find a pile with substantial card data
    pile_with_cards = Pile.joins(:cards).group('piles.id').having('COUNT(cards.id) > 10').first

    if pile_with_cards
      card = pile_with_cards.cards.by_position.first
      preview = card.content_preview(80)

      start_time = Time.now
      get category_pile_path(pile_with_cards.category, pile_with_cards)
      end_time = Time.now

      assert_response :success
      assert (end_time - start_time) < 5.0, "Pile with cards too slow: #{end_time - start_time}s"

      # Verify Action Text content is loaded
      assert_select "tbody##{pile_with_cards.cards_list_id} tr#card_#{card.id} td:nth-child(3)", text: preview
    end
  end

  test "should search efficiently across real-world medical terminology" do
    # Test search with real medical terms from seed data
    medical_terms = Card.joins(pile: :category)
                        .where(published: true, piles: { published: true }, categories: { published: true })
                        .limit(5)
                        .map { |card| card.front.to_plain_text.split.first }
                        .compact
                        .uniq

    medical_terms.each do |term|
      start_time = Time.now
      get search_index_path, params: { search: term }
      end_time = Time.now

      assert_response :success
      assert (end_time - start_time) < 5.0, "Search for '#{term}' too slow: #{end_time - start_time}s"

      # Should find relevant results
      assert_select ".search-result, .card, .pile, .category", minimum: 1
    end
  end

  test "should handle pagination with real-world dataset sizes" do
    # Test pagination on a category with many piles/cards
    large_category = Category.joins(:piles).group('categories.id').having('COUNT(piles.id) > 20').first

    if large_category
      # Test first page
      start_time = Time.now
      get category_piles_path(large_category, page: 1)
      end_time = Time.now

      assert_response :success
      assert (end_time - start_time) < 2.0, "First page too slow: #{end_time - start_time}s"

      # Test middle pages
      get category_piles_path(large_category, page: 2)
      assert_response :success

      # Test last page
      last_page = (large_category.piles.count / 20.0).ceil
      if last_page > 1
        get category_piles_path(large_category, page: last_page)
        assert_response :success
      end
    end
  end

  test "should handle concurrent requests with real-world data" do
    threads = []
    results = []

    # Simulate multiple users accessing different real-world data
    5.times do |i|
      threads << Thread.new do
        user = User.offset(i).first || User.first
        category = Category.offset(i).first || Category.first

        sign_in user if user

        start_time = Time.now
        get category_path(category)
        end_time = Time.now

        results << {
          thread_id: i,
          response_time: end_time - start_time,
          success: response.successful?,
        }
      end
    end

    threads.each(&:join)

    # All requests should succeed
    assert results.all? { |r| r[:success] }, "Some concurrent requests failed"

    # Response times should be reasonable
    avg_response_time = results.map { |r| r[:response_time] }.sum / results.length
    assert avg_response_time < 3.0, "Average concurrent response time too slow: #{avg_response_time}s"
  end

  test "should handle database query optimization with real-world relationships" do
    # Test N+1 query prevention with real data
    queries = []

    ActiveSupport::Notifications.subscribe("sql.active_record") do |*args|
      query = args.last[:sql]
      queries << query unless query.include?("SCHEMA") || query.include?("pg_attribute")
    end

    # Load a category with all its related data
    category = Category.joins(:piles).first
    get category_path(category)

    assert_response :success

    # Should not have excessive queries (indicates N+1)
    assert queries.length < 30, "Too many queries for category page: #{queries.length}"

    # Log queries for analysis
    puts "Query count for category page: #{queries.length}"
    queries.each_with_index do |query, i|
      puts "#{i + 1}: #{query[0..100]}..." if query.length > 100
    end
  end

  test "should handle memory usage with real-world Action Text content"   do
    # Test memory efficiency with rich text content
    pile_with_rich_content = Pile.joins(cards: :rich_text_front).first

    if pile_with_rich_content
      # Measure memory before
      GC.start
      memory_before = `ps -o rss= -p #{Process.pid}`.to_i

      # Load the pile with rich content
      get category_pile_path(pile_with_rich_content.category, pile_with_rich_content)

      # Measure memory after
      GC.start
      memory_after = `ps -o rss= -p #{Process.pid}`.to_i
      memory_increase = (memory_after - memory_before) / 1024.0 # MB

      assert_response :success
      assert memory_increase < 50.0, "Memory usage increased too much: #{memory_increase}MB"
    end
  end

  test "should handle real-world user authentication performance" do
    # Test authentication with real user data
    real_users = User.limit(10)

    real_users.each do |user|
      start_time = Time.now

      # Sign out and sign in with real user
      delete destroy_user_session_path
      post new_user_session_path, params: {
        user: {
          email: user.email,
          password: "password1234", # Assuming test password
        },
      }

      end_time = Time.now

      assert_response :redirect # Should redirect after successful login
      assert (end_time - start_time) < 2.0, "Authentication for #{user.email} too slow: #{end_time - start_time}s"
    end
  end
end
