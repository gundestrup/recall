require "test_helper"

class PileRoutesTest < ActionDispatch::IntegrationTest
  test "nested piles collection is routed to the modern controller" do
    route = Rails.application.routes.recognize_path("/categories/example/piles", method: :get)

    assert_equal "piles", route[:controller]
    assert_equal "index", route[:action]
    assert_equal "example", route[:category_id]
  end
end
