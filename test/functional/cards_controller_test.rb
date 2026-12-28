require "test_helper"

class CardRoutesTest < ActionDispatch::IntegrationTest
  test "nested cards collection is routed to the modern controller" do
    route = Rails.application.routes.recognize_path("/categories/example/piles/sample/cards", method: :get)

    assert_equal "cards", route[:controller]
    assert_equal "index", route[:action]
    assert_equal "example", route[:category_id]
    assert_equal "sample", route[:pile_id]
  end
end
