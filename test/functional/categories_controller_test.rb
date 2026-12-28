require "test_helper"

class CategoryRoutesTest < ActionDispatch::IntegrationTest
  test "categories collection is routed to the modern controller" do
    route = Rails.application.routes.recognize_path("/categories", method: :get)

    assert_equal "categories", route[:controller]
    assert_equal "index", route[:action]
  end
end
