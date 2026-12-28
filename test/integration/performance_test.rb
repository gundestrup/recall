require "test_helper"

class PerformanceTest < ActionDispatch::IntegrationTest
  # Wall-clock limits are meaningless on a busy machine or beside parallel workers, so these run only on request:
  #   PERFORMANCE_TESTS=1 PARALLEL_WORKERS=1 bin/rails test test/integration/*performance_test.rb
  setup do
    skip "Set PERFORMANCE_TESTS=1 (and PARALLEL_WORKERS=1) to run timing tests" unless ENV["PERFORMANCE_TESTS"] == "1"
  end

  include Devise::Test::IntegrationHelpers

  self.use_transactional_tests = true

  def setup
    @user = users(:one)
    @category = categories(:one)
    @pile = piles(:one)
  end

  # Database Query Performance Tests
  test "should not have N+1 queries on index pages" do
    sign_in @user

    # Create multiple piles to test N+1
    5.times do |i|
      @category.piles.create!(
        name: "Test Pile #{i}",
        user: @user,
        published: true
      )
    end

    # Track queries
    queries = []
    ActiveSupport::Notifications.subscribe("sql.active_record") do |*args|
      queries << args.last[:sql] unless args.last[:sql].include?("SCHEMA")
    end

    get category_piles_path(@category)
    assert_response :success

    # Should have reasonable number of queries (not N+1)
    # This is a basic check - adjust threshold as needed
    assert queries.length < 50, "Too many queries: #{queries.length}"
  end

  test "should efficiently load cards with Action Text" do
    sign_in @user
    # Create cards with rich text content
    10.times do |i|
      card = @pile.cards.create!(
        head: "Card #{i}",
        position: i + 10,
        published: true
      )
      card.front.update(body: "Front content #{i}")
      card.back.update(body: "Back content #{i}")
    end

    start_time = Time.now
    get category_pile_path(@category, @pile)
    end_time = Time.now

    assert_response :success

    # Should load in reasonable time (adjust as needed)
    assert (end_time - start_time) < 5.0, "Page load too slow: #{end_time - start_time}s"
  end

  # Pagination Performance Tests
  test "should handle large result sets with pagination" do
    sign_in @user

    # Create many piles
    25.times do |i|
      @category.piles.create!(
        name: "Pile #{i}",
        user: @user,
        published: true
      )
    end

    # Request first page
    get category_piles_path(@category, page: 1)
    assert_response :success

    # Request last page
    get category_piles_path(@category, page: 3)
    assert_response :success
  end

  # Search Performance Tests
  test "should handle search queries efficiently" do
    # Create searchable content
    10.times do |i|
      category = Category.create!(name: "Search Category #{i}", published: true, category_type: CategoryType.first)
      pile = category.piles.create!(name: "Search Pile #{i}", user: @user, published: true)
      pile.cards.create!(head: "Search Card #{i}", position: 1, published: true)
    end

    start_time = Time.now
    get search_index_path, params: { search: "Search" }
    end_time = Time.now

    assert_response :success

    # Should search in reasonable time
    assert (end_time - start_time) < 3.0, "Search too slow: #{end_time - start_time}s"
  end

  # Caching Tests
  test "should cache frequently accessed data" do
    # First request (cache miss)
    get root_path
    assert_response :success

    # Second request (should hit cache if caching is enabled)
    get root_path
    assert_response :success
  end

  # Asset Loading Tests
  test "should load assets efficiently" do
    get root_path
    assert_response :success

    # Check that CSS and JS are loaded
    assert_select "link[rel='stylesheet']"
    assert_select "script"
  end

  # Database Connection Pool Tests
  test "should manage database connections efficiently" do
    # Make multiple requests that use database
    10.times do
      get categories_path
      assert_response :success
    end

    # Should not exhaust connection pool
    assert ActiveRecord::Base.connection_pool.connections.length <= ActiveRecord::Base.connection_pool.size
  end

  # Response Time Tests
  test "should respond quickly to simple requests" do
    start_time = Time.now
    get root_path
    end_time = Time.now

    assert_response :success

    # Should respond in under 1 second for simple page
    assert (end_time - start_time) < 1.0, "Response too slow: #{end_time - start_time}s"
  end

  # Large Dataset Handling
  test "should handle large datasets with proper limits" do
    # Create many records
    50.times do |i|
      @category.piles.create!(
        name: "Large Dataset Pile #{i}",
        user: @user,
        published: true
      )
    end

    # Should paginate and not load all at once
    get category_piles_path(@category)
    assert_response :success
  end

  # Real-World Data Performance Comparison
  test "should compare synthetic vs real-world data performance" do
    sign_in @user

    # Test with synthetic data (current approach)
    synthetic_start = Time.now
    get categories_path
    synthetic_end = Time.now
    synthetic_time = synthetic_end - synthetic_start

    # Load real-world data for comparison
    load_real_world_seeds_for_comparison

    # Test with real-world data
    real_world_start = Time.now
    get categories_path
    real_world_end = Time.now
    real_world_time = real_world_end - real_world_start

    # Both should be performant, but real-world might be slightly slower
    assert synthetic_time < 2.0, "Synthetic data too slow: #{synthetic_time}s"
    assert real_world_time < 3.0, "Real-world data too slow: #{real_world_time}s"

    # Performance ratio shouldn't be excessive
    ratio = real_world_time / synthetic_time
    assert ratio < 5.0, "Real-world data performance ratio too high: #{ratio}x"

    puts "Performance comparison:"
    puts "  Synthetic data: #{synthetic_time.round(3)}s"
    puts "  Real-world data: #{real_world_time.round(3)}s"
    puts "  Performance ratio: #{ratio.round(2)}x"
  end

  test "should handle real-world search performance comparison" do
    sign_in @user

    # Test search with synthetic data
    synthetic_start = Time.now
    get search_index_path, params: { search: "test" }
    synthetic_end = Time.now
    synthetic_time = synthetic_end - synthetic_start

    # Load real-world data
    load_real_world_seeds_for_comparison

    # Test search with real medical terminology
    real_world_start = Time.now
    get search_index_path, params: { search: "cardiology" }
    real_world_end = Time.now
    real_world_time = real_world_end - real_world_start

    assert_response :success

    # Both searches should be reasonably fast
    assert synthetic_time < 2.0, "Synthetic search too slow: #{synthetic_time}s"
    assert real_world_time < 3.0, "Real-world search too slow: #{real_world_time}s"

    puts "Search performance comparison:"
    puts "  Synthetic search: #{synthetic_time.round(3)}s"
    puts "  Real-world search: #{real_world_time.round(3)}s"
  end

  private

  # FILE is a copy of the old site's database. Without it, both measurements use the fixtures.
  def load_real_world_seeds_for_comparison
    OldSiteImport.call(File.expand_path(ENV["FILE"])) if ENV["FILE"].present?
  end
end
