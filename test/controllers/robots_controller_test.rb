require "test_helper"

class RobotsControllerTest < ActionController::TestCase
  tests RobotsController
  # Default user agents with symbol keys (the controller accesses agent[:name],
  # agent[:allow], agent[:disallow] using symbol keys).
  def default_agents
    [
      { name: "*", allow: [ "/" ], disallow: [] },
    ]
  end

  # Temporarily override RobotsConfig class methods (minitest 6 has no mock/stub).
  def with_robots_config(user_agents:, custom_rules: [])
    original_ua = RobotsConfig.method(:user_agents)
    original_cr = RobotsConfig.method(:custom_rules)
    RobotsConfig.define_singleton_method(:user_agents) { user_agents }
    RobotsConfig.define_singleton_method(:custom_rules) { custom_rules }
    begin
      yield
    ensure
      RobotsConfig.define_singleton_method(:user_agents, original_ua)
      RobotsConfig.define_singleton_method(:custom_rules, original_cr)
    end
  end

  def get_robots(user_agents: default_agents, custom_rules: [])
    with_robots_config(user_agents: user_agents, custom_rules: custom_rules) do
      get :show
    end
  end

  test "should get robots.txt successfully" do
    get_robots
    assert_response :success
  end

  test "should return text/plain content type" do
    get_robots
    assert_equal "text/plain", @response.media_type
  end

  test "should not use a layout" do
    get_robots
    # A plain-text robots.txt should not be wrapped in an HTML layout
    assert_not @response.body.include?("<html")
    assert_not @response.body.include?("<!DOCTYPE")
  end

  test "should include documentation comment" do
    get_robots
    assert @response.body.include?("# See https://www.robotstxt.org/robotstxt.html")
  end

  test "should include default user-agent wildcard" do
    get_robots
    assert @response.body.include?("User-agent: *")
  end

  test "should include allow rules for default user-agent" do
    get_robots
    assert @response.body.include?("Allow: /")
  end

  test "should include sitemap url" do
    get_robots
    assert @response.body.include?("Sitemap: #{RobotsConfig.sitemap_url}")
  end

  test "should end with a trailing newline via join" do
    get_robots
    # The content array ends with an empty string, producing a trailing newline
    assert @response.body.end_with?("\n")
  end

  test "should include disallow rules when configured" do
    agents = [
      { name: "*", allow: [ "/" ], disallow: [ "/admin", "/private" ] },
    ]
    get_robots(user_agents: agents)
    assert_response :success
    assert @response.body.include?("Disallow: /admin")
    assert @response.body.include?("Disallow: /private")
  end

  test "should include allow rules for configured user agents" do
    agents = [
      { name: "Googlebot", allow: [ "/", "/search" ], disallow: [] },
    ]
    get_robots(user_agents: agents)
    assert_response :success
    assert @response.body.include?("User-agent: Googlebot")
    assert @response.body.include?("Allow: /search")
  end

  test "should include custom rules when configured" do
    get_robots(custom_rules: [ "Crawl-delay: 10", "Host: https://irecall.dk" ])
    assert_response :success
    assert @response.body.include?("Crawl-delay: 10")
    assert @response.body.include?("Host: https://irecall.dk")
  end

  test "should handle multiple user agents" do
    agents = [
      { name: "Googlebot", allow: [ "/" ], disallow: [ "/private" ] },
      { name: "Bingbot", allow: [ "/public" ], disallow: [ "/admin" ] },
    ]
    get_robots(user_agents: agents)
    assert_response :success
    assert @response.body.include?("User-agent: Googlebot")
    assert @response.body.include?("User-agent: Bingbot")
    assert @response.body.include?("Disallow: /private")
    assert @response.body.include?("Disallow: /admin")
    assert @response.body.include?("Allow: /public")
  end

  test "should handle empty allow and disallow lists" do
    agents = [
      { name: "BadBot", allow: [], disallow: [] },
    ]
    get_robots(user_agents: agents)
    assert_response :success
    assert @response.body.include?("User-agent: BadBot")
  end

  test "should always include sitemap even with no user agents" do
    get_robots(user_agents: [], custom_rules: [])
    assert_response :success
    assert @response.body.include?("Sitemap: #{RobotsConfig.sitemap_url}")
  end

  test "should combine user agents, custom rules, and sitemap" do
    agents = [
      { name: "*", allow: [ "/" ], disallow: [ "/admin" ] },
    ]
    rules = [ "Crawl-delay: 5" ]
    get_robots(user_agents: agents, custom_rules: rules)
    assert_response :success
    body = @response.body
    assert body.include?("User-agent: *")
    assert body.include?("Allow: /")
    assert body.include?("Disallow: /admin")
    assert body.include?("Crawl-delay: 5")
    assert body.include?("Sitemap: #{RobotsConfig.sitemap_url}")
  end

  test "should render the complete robots document in order" do
    agents = [
      { name: "Crawler", allow: [ "/public", "/search" ], disallow: [ "/admin" ] },
      { name: "OtherBot", allow: [], disallow: [ "/private" ] },
    ]
    rules = [ "Crawl-delay: 10", "Host: https://example.test" ]

    get_robots(user_agents: agents, custom_rules: rules)

    assert_equal <<~ROBOTS, @response.body
      # See https://www.robotstxt.org/robotstxt.html for documentation on how to use the robots.txt file

      User-agent: Crawler
      Allow: /public
      Allow: /search
      Disallow: /admin

      User-agent: OtherBot
      Disallow: /private

      Crawl-delay: 10
      Host: https://example.test
      Sitemap: #{RobotsConfig.sitemap_url}
    ROBOTS
  end
end
