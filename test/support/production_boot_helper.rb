# frozen_string_literal: true

require "open3"

# Boots the real production environment in a separate process and runs a script in it. The test environment has
# its own settings, so it cannot show what production is missing. The script reports with `puts "RESULT " + {...}.to_json`.
module ProductionBootHelper
  def boot_production(script, variables = {})
    Dir.mktmpdir do |dir|
      env = { "RAILS_ENV" => "production", "SECRET_KEY_BASE_DUMMY" => "1", "RAILS_LOG_TO_STDOUT" => "1",
              "DATABASE_URL" => nil, "DATABASE_PATH" => File.join(dir, "production.sqlite3") }.merge(variables)
      output, status = Open3.capture2e(env, Rails.root.join("bin/rails").to_s, "runner", script, chdir: Rails.root.to_s)
      line = output.lines.find { |candidate| candidate.start_with?("RESULT ") }

      assert status.success? && line, "production did not boot:\n#{output.lines.first(5).join}"
      JSON.parse(line.delete_prefix("RESULT "))
    end
  end
end
