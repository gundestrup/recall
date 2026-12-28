# frozen_string_literal: true

require "test_helper"

# A list must not run more queries because it has more rows. The cache store of the suite keeps nothing, so every
# row is really rendered here.
class QueryCountTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:two)
    @type = category_types(:one)
    @category = Category.create!(name: "Counted category", category_type: @type, published: true)
    @pile = @category.piles.create!(name: "Counted pile", user: @user, published: true)
    add_rows(2)
  end

  test "lists run the same number of queries for a guest however many rows they show" do
    assert_same_number_of_queries
  end

  test "lists run the same number of queries for a user however many rows they show" do
    sign_in @user
    assert_same_number_of_queries
  end

  private

  def assert_same_number_of_queries
    paths = [ categories_path, category_path(@category), category_piles_path(@category), category_pile_path(@category, @pile),
              category_pile_cards_path(@category, @pile), search_index_path(search: "Counted"), user_path(@user),
              feeds_path(format: :rss), feeds_path(format: :json),
              csv_export_category_pile_path(@category, @pile), json_export_category_pile_path(@category, @pile),
              xml_export_category_pile_path(@category, @pile) ]
    before = paths.index_with { |path| count_queries(path) }
    add_rows(5)

    more = paths.filter_map do |path|
      after = count_queries(path)
      "#{path}: #{before[path]} -> #{after}" if after > before[path]
    end

    assert_empty more
  end

  def add_rows(number)
    number.times do
      @rows = @rows.to_i + 1
      Category.create!(name: "Counted category #{@rows}", category_type: @type, published: true)
      author = User.create!(name: "Author #{@rows}", title: "Student", email: "author#{@rows}@example.com", password: "password1234", confirmed_at: Time.current)
      @category.piles.create!(name: "Counted by another #{@rows}", user: author, published: true)
      @category.piles.create!(name: "Counted pile #{@rows}", user: @user, published: true)
      @pile.cards.create!(head: "Counted card #{@rows}", front: "Counted question", back: "Answer", published: true)
    end
  end

  # Counts answers from the query cache too: one lookup per row is the mistake to find, also when Rails hides it.
  def count_queries(path)
    queries = 0
    count = ->(event) { queries += 1 unless event.payload[:name] == "SCHEMA" }
    ActiveSupport::Notifications.subscribed(count, "sql.active_record") { get path }
    assert_response :success, path
    queries
  end
end
