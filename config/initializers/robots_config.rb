# frozen_string_literal: true

# Configuration for robots.txt generation
# Supports both environment variables and YAML config file

class RobotsConfig
  class << self
    def config
      @config ||= load_config
    end

    def site_url
      # Priority: YAML config > Environment variable > Default
      env_config = config.dig("environments", Rails.env) || {}
      env_config["site_url"] || ENV.fetch("SITE_URL") { default_site_url }
    end

    def sitemap_url
      "#{site_url}/sitemap.xml"
    end

    def user_agents
      (config["user_agents"] || default_user_agents).map { |agent| agent.with_indifferent_access }
    end

    def custom_rules
      config["custom_rules"] || []
    end

    private

    def load_config
      # TODO: Load from config/robots.yml if it exists
      # For now, return empty config to use defaults
      if File.exist?(Rails.root.join("config", "robots.yml"))
        YAML.load_file(Rails.root.join("config", "robots.yml")) || {}
      else
        {}
      end
    end

    def default_site_url
      # Use centralized APP_HOST and APP_PROTOCOL configuration
      protocol = ENV.fetch("APP_PROTOCOL") { Rails.env.production? ? "https" : "http" }
      host = ENV.fetch("APP_HOST") do
        case Rails.env
        when "production"
          "irecall.dk"
        when "staging"
          "staging.irecall.dk"
        else
          "localhost:3000"
        end
      end
      "#{protocol}://#{host}"
    end

    def default_user_agents
      [
        {
          "name" => "*",
          "allow" => [ "/" ],
          "disallow" => [],
        },
      ]
    end
  end
end
