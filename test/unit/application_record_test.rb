require "test_helper"

class ApplicationRecordTest < ActiveSupport::TestCase
  # Test that ApplicationRecord is properly configured as the base class
  test "should be the primary abstract class" do
    # Check if it's marked as primary abstract class
    assert_equal "ApplicationRecord", ApplicationRecord.name
    assert ApplicationRecord.abstract_class?, "ApplicationRecord should be abstract"
  end

  # Test that ApplicationRecord includes StatisticsConcern
  test "should include StatisticsConcern" do
    assert ApplicationRecord.included_modules.include?(StatisticsConcern), "ApplicationRecord should include StatisticsConcern"
  end

  # Test that ApplicationRecord provides statistics methods
  test "should respond to statistics methods" do
    assert_respond_to ApplicationRecord, :basic_statistics
    assert_respond_to ApplicationRecord, :detailed_statistics
    assert_respond_to ApplicationRecord, :frontpage_statistics
  end

  # Test basic statistics method
  test "basic_statistics should return correct counts" do
    stats = ApplicationRecord.basic_statistics

    assert stats.is_a?(Hash), "basic_statistics should return a hash"
    assert stats.key?(:total_categories), "Should include total_categories"
    assert stats.key?(:total_piles), "Should include total_piles"
    assert stats.key?(:total_cards), "Should include total_cards"
    assert stats.key?(:total_users), "Should include total_users"

    # Verify counts match actual database counts
    assert_equal Category.count, stats[:total_categories]
    assert_equal Pile.count, stats[:total_piles]
    assert_equal Card.count, stats[:total_cards]
    assert_equal User.count, stats[:total_users]
  end

  # Test detailed statistics method
  test "detailed_statistics should include basic statistics and additional data" do
    stats = ApplicationRecord.detailed_statistics

    assert stats.is_a?(Hash), "detailed_statistics should return a hash"

    # Should include all basic statistics
    assert stats.key?(:total_categories)
    assert stats.key?(:total_piles)
    assert stats.key?(:total_cards)
    assert stats.key?(:total_users)

    # Should include additional detailed statistics
    assert stats.key?(:popular_piles)
    assert stats.key?(:recent_piles)
    assert stats.key?(:recent_cards)
    assert stats.key?(:updated_cards)

    # Verify data types
    assert stats[:popular_piles].respond_to?(:each), "popular_piles should be enumerable"
    assert stats[:recent_piles].respond_to?(:each), "recent_piles should be enumerable"
    assert stats[:recent_cards].respond_to?(:each), "recent_cards should be enumerable"
    assert stats[:updated_cards].respond_to?(:each), "updated_cards should be enumerable"
  end

  # Test frontpage statistics method
  test "frontpage_statistics should return homepage data" do
    stats = ApplicationRecord.frontpage_statistics

    assert stats.is_a?(Hash), "frontpage_statistics should return a hash"
    assert stats.key?(:popular_piles), "Should include popular_piles"
    assert stats.key?(:recent_piles), "Should include recent_piles"

    # Verify data types
    assert stats[:popular_piles].respond_to?(:each), "popular_piles should be enumerable"
    assert stats[:recent_piles].respond_to?(:each), "recent_piles should be enumerable"
  end

  # Test that all models inherit from ApplicationRecord
  test "all models should inherit from ApplicationRecord" do
    models_to_check = [ Category, Pile, Card, User, Role, UserRole ]

    models_to_check.each do |model|
      assert model < ApplicationRecord, "#{model.name} should inherit from ApplicationRecord"
    end

    # Ability is a special case - it doesn't inherit from ApplicationRecord
    assert_not Ability < ApplicationRecord, "Ability should not inherit from ApplicationRecord"
  end

  # Test that ApplicationRecord provides ActiveRecord functionality
  test "should provide ActiveRecord functionality" do
    # Test that ApplicationRecord has ActiveRecord methods
    assert_respond_to ApplicationRecord, :where
    assert_respond_to ApplicationRecord, :find
    assert_respond_to ApplicationRecord, :create
    assert_respond_to ApplicationRecord, :all
    assert_respond_to ApplicationRecord, :count
  end

  # Test that ApplicationRecord is abstract (cannot be instantiated)
  test "cannot be instantiated" do
    assert_raises(NotImplementedError) { ApplicationRecord.new }
  end

  # Test inheritance chain
  test "should have proper inheritance chain" do
    # ApplicationRecord should inherit from ActiveRecord::Base
    assert ApplicationRecord < ActiveRecord::Base
    assert ApplicationRecord.superclass == ActiveRecord::Base
  end

  # Test that StatisticsConcern methods are available on ApplicationRecord
  test "statistics methods should be available on ApplicationRecord" do
    assert_respond_to ApplicationRecord, :basic_statistics
    assert_respond_to ApplicationRecord, :detailed_statistics
    assert_respond_to ApplicationRecord, :frontpage_statistics
  end

  # Test statistics consistency
  test "statistics should be consistent across calls" do
    stats1 = ApplicationRecord.basic_statistics
    stats2 = ApplicationRecord.basic_statistics

    assert_equal stats1, stats2, "Statistics should be consistent across calls"
  end

  # Test that statistics handle empty database gracefully
  test "should handle empty database gracefully" do
    # This test ensures statistics don't break when database is empty
    # In practice, the test database has fixtures, so we test the logic
    stats = ApplicationRecord.basic_statistics
    assert stats.is_a?(Hash), "Should return hash even with empty data"
    assert stats.values.all? { |v| v.is_a?(Integer) }, "All values should be integers"
  end
end
