# frozen_string_literal: true

# Controller for dynamic robots.txt generation
class RobotsController < ApplicationController
  layout false

  def show
    render plain: robots_content, content_type: "text/plain"
  end

  private

  def robots_content
    content = []
    content << "# See https://www.robotstxt.org/robotstxt.html for documentation on how to use the robots.txt file"
    content << ""

    # Add user agent rules
    RobotsConfig.user_agents.each do |agent|
      content << "User-agent: #{agent[:name]}"

      Array(agent[:allow]).each do |path|
        content << "Allow: #{path}"
      end

      Array(agent[:disallow]).each do |path|
        content << "Disallow: #{path}"
      end

      content << ""
    end

    # Add custom rules
    RobotsConfig.custom_rules.each do |rule|
      content << rule
    end

    # Add sitemap
    content << "Sitemap: #{RobotsConfig.sitemap_url}"
    content << ""

    content.join("\n")
  end
end
