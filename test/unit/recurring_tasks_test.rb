require "test_helper"
require "fugit"

class RecurringTasksTest < ActiveSupport::TestCase
  setup do
    @tasks = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true).fetch("production")
  end

  test "production tasks have a valid schedule" do
    @tasks.each do |key, options|
      assert_instance_of Fugit::Cron, Fugit.parse(options["schedule"], multi: :fail), key
    end
  end

  test "query statistics task gives SQLite statistics" do
    SolidQueue::RecurringJob.perform_now(@tasks.dig("update_query_statistics", "command"))

    assert_includes ActiveRecord::Base.connection.select_values("SELECT tbl FROM sqlite_stat1"), "cards"
  end
end
