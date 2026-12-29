require "test_helper"

class SearchRoutesTest < ActionDispatch::IntegrationTest
  test "search collection is routed to the modern controller" do
    route = Rails.application.routes.recognize_path("/search", method: :get)

    assert_equal "search", route[:controller]
    assert_equal "index", route[:action]
  end
end
