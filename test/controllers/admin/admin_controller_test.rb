require "test_helper"

class Admin::AdminControllerTest < ActionDispatch::IntegrationTest
  fixtures :users, :roles, :user_roles

  include Devise::Test::IntegrationHelpers

  def setup
    @admin = users(:one)
    @admin.roles << roles(:admin) unless @admin.roles.include?(roles(:admin))

    @regular_user = users(:two)
  end

  # Authorization tests
  test "guest cannot access admin root" do
    get admin_root_path
    assert_response :redirect
  end

  test "regular user cannot access admin root" do
    sign_in @regular_user
    get admin_root_path
    assert_response :redirect
  end

  test "admin can access admin root" do
    sign_in @admin
    get admin_root_path
    # Debug: check if the action raised
    assert_response :success
  end

  test "admin index renders dashboard with stats" do
    sign_in @admin
    get admin_root_path

    assert_response :success
    assert_select "body"
  end

  test "admin dashboard is translated to Danish" do
    sign_in @admin
    get admin_root_path(locale: "da")

    assert_response :success
    assert_select "h1", text: "Administration"
    assert_select "a.button", text: "Administrer brugere"
    assert_select "a.button svg.lucide-circle-user"
    assert_no_match(/translation missing/, response.body)
  end

  test "admin user index shows users" do
    sign_in @admin
    get admin_users_path

    assert_response :success
  end

  test "admin user shows user when id provided" do
    sign_in @admin
    get admin_user_path(@regular_user)

    assert_response :success
  end

  test "admin user path requires an id" do
    assert_raises(ActionController::UrlGenerationError) { admin_user_path }
  end

  test "admin dashboard shows the database size and no longer links to Blazer or PgHero" do
    sign_in @admin
    get admin_root_path

    assert_response :success
    assert_select "p.help", text: /Size: \d+ \w+/
    assert_select "a[href=?]", "/blazer", count: 0
    assert_select "a[href=?]", "/pghero", count: 0
  end

  test "the removed analytics engines are gone for everyone, admins included" do
    sign_in @admin

    [ "/blazer", "/pghero" ].each do |path|
      get path

      assert_response :not_found, path
    end
  end

  test "admin yjit_performance renders" do
    sign_in @admin
    get admin_yjit_performance_path

    assert_response :success
  end

  # Maintenance tests
  test "admin can access maintenance page" do
    sign_in @admin
    get admin_maintenance_path

    assert_response :success
  end

  test "admin run maintenance task with invalid task redirects with alert" do
    sign_in @admin
    post admin_run_maintenance_task_path, params: { task_id: "nonexistent" }

    assert_response :redirect
    assert_match "Invalid task", flash[:alert]
  end

  test "admin run maintenance task with valid task" do
    sign_in @admin
    # slugs_check is non-dangerous
    post admin_run_maintenance_task_path, params: { task_id: "slugs_check" }

    assert_response :redirect
  end

  test "admin run slugs_generate task" do
    sign_in @admin
    post admin_run_maintenance_task_path, params: { task_id: "slugs_generate" }

    assert_response :redirect
  end

  Admin::AdminController::MAINTENANCE_TASKS.each do |key, task|
    test "admin runs maintenance task #{key} successfully" do
      sign_in @admin
      post admin_run_maintenance_task_path, params: { task_id: key, confirm: "true" }

      assert_redirected_to admin_maintenance_path
      assert_nil flash[:alert], "task #{key} failed: #{flash[:alert]}"
      assert_match "completed successfully", flash[:notice]
    end
  end

  test "admin can run the same maintenance task twice" do
    sign_in @admin
    2.times do
      post admin_run_maintenance_task_path, params: { task_id: "slugs_check" }
      assert_nil flash[:alert], flash[:alert]
    end
  end

  # Maintenance logs tests
  test "admin can access maintenance logs" do
    sign_in @admin
    get admin_maintenance_logs_path

    assert_response :success
  end

  test "admin maintenance logs with specific log file" do
    sign_in @admin
    get admin_maintenance_logs_path, params: { log_file: "test.log" }

    assert_response :success
  end

  test "admin maintenance logs text format with nonexistent file returns 404" do
    sign_in @admin
    get admin_maintenance_logs_path(format: :text, log_file: "nonexistent.log")

    assert_response :not_found
  end

  test "admin maintenance logs cannot access paths outside the log directory" do
    sign_in @admin
    get admin_maintenance_logs_path(format: :text, log_file: "../../config/application.log")

    assert_response :not_found
  end

  # Truncate log tests
  test "admin truncate log with blank file redirects with alert" do
    sign_in @admin
    post admin_truncate_log_path

    assert_response :redirect
    assert_match "Invalid log file", flash[:alert]
  end

  test "admin truncate log with non-log file redirects with alert" do
    sign_in @admin
    post admin_truncate_log_path, params: { log_file: "notalog.txt" }

    assert_response :redirect
    assert_match "Invalid log file", flash[:alert]
  end

  test "admin cannot truncate a path outside the log directory" do
    sign_in @admin
    post admin_truncate_log_path, params: { log_file: "../config/application.log" }

    assert_response :redirect
    assert_match "Invalid log file", flash[:alert]
  end

  test "admin truncate log with nonexistent file redirects with alert" do
    sign_in @admin
    post admin_truncate_log_path, params: { log_file: "nonexistent.log" }

    assert_response :redirect
    assert_match "does not exist", flash[:alert]
  end

  test "admin truncate existing log file" do
    sign_in @admin
    log_path = Rails.root.join("log", "test_truncate.log")
    File.write(log_path, "test content\n")

    begin
      post admin_truncate_log_path, params: { log_file: "test_truncate.log" }

      assert_response :redirect
      assert_match "truncated", flash[:notice]
      assert_equal "", File.read(log_path)
    ensure
      File.delete(log_path) if File.exist?(log_path)
    end
  end

  # Delete log tests
  test "admin delete log with blank file redirects with alert" do
    sign_in @admin
    delete admin_delete_log_path

    assert_response :redirect
    assert_match "Invalid log file", flash[:alert]
  end

  test "admin delete log with non-log file redirects with alert" do
    sign_in @admin
    delete admin_delete_log_path, params: { log_file: "notalog.txt" }

    assert_response :redirect
    assert_match "Invalid log file", flash[:alert]
  end

  test "admin delete current log file redirects with alert" do
    sign_in @admin
    delete admin_delete_log_path, params: { log_file: "test.log" }

    assert_response :redirect
    assert_match "Cannot delete current", flash[:alert]
  end

  test "admin delete nonexistent log file redirects with alert" do
    sign_in @admin
    delete admin_delete_log_path, params: { log_file: "nonexistent.log" }

    assert_response :redirect
    assert_match "does not exist", flash[:alert]
  end

  test "admin delete existing non-current log file" do
    sign_in @admin
    log_path = Rails.root.join("log", "old_backup.log")
    File.write(log_path, "old content\n")

    begin
      delete admin_delete_log_path, params: { log_file: "old_backup.log" }

      assert_response :redirect
      assert_match "deleted", flash[:notice]
      assert_not File.exist?(log_path)
    ensure
      File.delete(log_path) if File.exist?(log_path)
    end
  end

test "admin metric helpers cover success fallback and error paths" do
    controller = Admin::AdminController.new
    with_singleton_method(controller, :get_memory_usage, { total_mb: 100, used_mb: 40, available_mb: 60, usage_percent: 40.0 }) do
      with_singleton_method(controller, :get_disk_usage, { total: "1G", used: "400M", available: "600M", usage_percent: 40 }) do
        with_singleton_method(controller, :get_cpu_usage, { load_average: 0.5, cpu_count: 2, load_percentage: 25.0 }) do
          result = controller.send(:get_system_performance)
          assert_equal 40, result[:memory][:used_mb]
          assert_equal 40, result[:disk][:usage_percent]
        end
      end
    end

    fallback_controller = Admin::AdminController.new
    with_singleton_method(File, :exist?, ->(*_args) { false }) do
      assert_equal({ status: "unsupported", platform: RUBY_PLATFORM }, fallback_controller.send(:get_memory_usage))
      assert_equal({ status: "unsupported", platform: RUBY_PLATFORM }, fallback_controller.send(:get_cpu_usage))
    end
    connection = ActiveRecord::Base.connection
    with_singleton_method(connection, :active?, false) do
      assert_equal({ status: "unhealthy", database: "disconnected" }, controller.send(:get_health_status))
    end
    with_singleton_method(connection, :active?, -> { raise "down" }) do
      assert_equal({ status: "error", database: "disconnected", error: "down" }, controller.send(:get_health_status))
    end
    assert_kind_of Hash, controller.send(:get_memory_usage)
  end

  test "admin private helpers cover background jobs and recurring task branches" do
    controller = Admin::AdminController.new
    require "rake"
    solid_queue = Module.new
    job = Class.new { define_singleton_method(:count) { 2 } }
    failed = Class.new { define_singleton_method(:count) { 0 } }
    process = Class.new { define_singleton_method(:count) { 1 } }
    solid_queue.const_set(:Job, job)
    solid_queue.const_set(:FailedExecution, failed)
    solid_queue.const_set(:Process, process)
    solid_queue.const_set(:VERSION, "test")

    original_solid_queue = SolidQueue if defined?(SolidQueue)
    Object.send(:remove_const, :SolidQueue) if defined?(SolidQueue)
    Object.const_set(:SolidQueue, solid_queue)
    begin
      status = controller.send(:get_background_jobs_status)
      assert_equal "active", status[:status]
      failed.define_singleton_method(:count) { 1 }
      assert_equal "warning", controller.send(:get_background_jobs_status)[:status]
      job.define_singleton_method(:count) { 0 }
      failed.define_singleton_method(:count) { 0 }
      assert_equal "idle", controller.send(:get_background_jobs_status)[:status]
    ensure
      Object.send(:remove_const, :SolidQueue)
      Object.const_set(:SolidQueue, original_solid_queue) if original_solid_queue
    end

    assert_kind_of Array, controller.send(:get_recurring_tasks)
    assert_equal [], controller.send(:recurring_tasks_from_config)
    assert_equal [], controller.send(:get_log_content, "definitely-missing.log")
  end

  test "recurring task configuration errors return an empty list" do
    controller = Admin::AdminController.new

    with_singleton_method(Rails, :root, -> { raise "invalid root" }) do
      assert_equal [], controller.send(:recurring_tasks_from_config)
    end
  end

  test "admin private helpers cover log and database error handling" do
    controller = Admin::AdminController.new
    pool = ApplicationRecord.connection_pool
    original_stat = pool.method(:stat)
    pool.define_singleton_method(:stat) { raise "pool" }
    assert_equal 0, controller.send(:get_database_connections)
    pool.define_singleton_method(:stat, original_stat)

    assert_match(/\A[\d.]+ (Bytes|KB|MB|GB)\z/, controller.send(:get_database_size))
    with_singleton_method(File, :size, ->(*) { raise "no size" }) do
      assert_nil controller.send(:get_database_size)
    end

    assert_kind_of Array, controller.send(:get_log_content, "definitely-missing.log")
    assert_nil controller.send(:extract_timestamp, "[not-a-date")
    assert_nil controller.send(:extract_timestamp, "plain log line")
    assert_kind_of Array, controller.send(:get_log_files) if Dir.exist?(Rails.root.join("log"))
  end

  test "admin helper error and fallback branches" do
    controller = Admin::AdminController.new

    assert_equal({ error: "memory" }, with_singleton_method(File, :exist?, ->(*) { true }) {
      with_singleton_method(File, :read, ->(*) { raise "memory" }) { controller.send(:get_memory_usage) }
    })
    assert_equal({ error: "cpu" }, with_singleton_method(File, :exist?, ->(*) { true }) {
      with_singleton_method(File, :read, ->(*) { raise "cpu" }) { controller.send(:get_cpu_usage) }
    })
    disk_error = controller.define_singleton_method(:get_disk_usage) { raise "disk" }.then { controller.send(:get_system_performance) }
    assert_equal "disk", disk_error[:error]
    assert_kind_of Time, disk_error[:timestamp]

    meminfo = "MemTotal:       204800 kB\nMemAvailable:   102400 kB\n"
    memory = with_singleton_method(File, :exist?, ->(*) { true }) {
      with_singleton_method(File, :read, ->(*) { meminfo }) { controller.send(:get_memory_usage) }
    }
    assert_equal({ total_mb: 200, used_mb: 100, available_mb: 100, usage_percent: 50.0 }, memory)
    cpu = with_singleton_method(File, :exist?, ->(*) { true }) {
      with_singleton_method(File, :read, ->(*) { "0.25 1 1\n" }) { controller.send(:get_cpu_usage) }
    }
    assert_equal 0.25, cpu[:load_average]
  end

  test "admin helper configuration and yjit branches" do
    controller = Admin::AdminController.new
    assert_equal [], with_singleton_method(File, :exist?, ->(*) { false }) { controller.send(:recurring_tasks_from_config) }
    assert_equal [], with_singleton_method(File, :exist?, ->(*) { true }) {
      with_singleton_method(YAML, :load_file, ->(*) { raise "bad config" }) { controller.send(:recurring_tasks_from_config) }
    }
    recurring = with_singleton_method(Rails, :env, "production") {
      controller.send(:recurring_tasks_from_config)
    }
    assert_equal "clear_solid_queue_finished_jobs", recurring.first[:name]
    assert_equal "every hour at minute 12", recurring.first[:schedule]

    yjit = controller.send(:get_yjit_stats)
    assert yjit.key?(:enabled)
    if defined?(RubyVM::YJIT)
      assert_equal({ enabled: false, message: "YJIT is available but not enabled" },
        with_singleton_method(RubyVM::YJIT, :enabled?, false) { controller.send(:get_yjit_stats) })
    end
  end

  test "admin helper log and task result branches" do
    controller = Admin::AdminController.new

    log = Rails.root.join("log", "coverage_read.log")
    File.write(log, "[2025-01-01T12:00:00 #1] hello\nplain\n")
    begin
      content = controller.send(:get_log_content, "coverage_read.log", 1)
      assert_equal 1, content.length
      assert_nil controller.send(:extract_timestamp, "[2025-99-99T99:99:99 bad]")
      assert_equal [], controller.send(:get_log_files).select { |f| f[:name] == "missing.log" }
    ensure
      File.delete(log) if File.exist?(log)
    end
  end

  test "admin helper remaining branches" do
    controller = Admin::AdminController.new

    recurring_task = Struct.new(:key, :schedule, :description).new("key", "hourly", "desc")
    with_singleton_method(SolidQueue::RecurringTask, :all, [ recurring_task ]) do
      assert_equal [ { name: "key", schedule: "hourly", description: "desc" } ], controller.send(:get_recurring_tasks)
    end
    with_singleton_method(SolidQueue::RecurringTask, :all, -> { raise "queue" }) do
      assert_kind_of Array, controller.send(:get_recurring_tasks)
    end

    with_singleton_method(RubyVM::YJIT, :enabled?, true) do
      stats = { ratio_in_yjit: 0.5, compiled_iseq_count: 1, compiled_block_count: 2,
                invalidation_count: 3, inline_code_size: 1024, outlined_code_size: 2048,
                live_page_count: 4, freed_page_count: 5 }
      with_singleton_method(RubyVM::YJIT, :runtime_stats, stats) do
        assert_equal true, controller.send(:get_yjit_stats)[:enabled]
      end
    end

    with_singleton_method(RubyVM::YJIT, :runtime_stats, -> { raise "yjit" }) do
      with_singleton_method(RubyVM::YJIT, :enabled?, true) { assert_equal "yjit", controller.send(:get_yjit_stats)[:error] }
    end
    with_singleton_method(controller, :`, ->(*) { raise "disk" }) do
      assert_equal "disk", controller.send(:get_disk_usage)[:error]
    end
  end

  test "admin helper and maintenance rescue branches" do
    controller = Admin::AdminController.new
    original_queue = SolidQueue
    Object.send(:remove_const, :SolidQueue)
    begin
      assert_equal "not_configured", controller.send(:get_background_jobs_status)[:status]
    ensure
      Object.const_set(:SolidQueue, original_queue)
    end

    with_singleton_method(SolidQueue::Job, :count, -> { raise "queue" }) do
      assert_equal "error", controller.send(:get_background_jobs_status)[:status]
    end
    with_singleton_method(File, :exist?, ->(*) { true }) do
      with_singleton_method(YAML, :load_file, ->(*) { raise "config" }) do
        assert_equal [], controller.send(:recurring_tasks_from_config)
      end
    end
    original_yjit = RubyVM.const_get(:YJIT)
    RubyVM.send(:remove_const, :YJIT)
    begin
      assert_equal({ enabled: false, message: "YJIT not available in this Ruby version" }, controller.send(:get_yjit_stats))
    ensure
      RubyVM.const_set(:YJIT, original_yjit)
    end

    with_singleton_method(File, :write, ->(*) { raise "write" }) do
      sign_in @admin
      post admin_truncate_log_path, params: { log_file: "test.log" }
      assert_match "Failed to truncate", flash[:alert]
    end
    log = Rails.root.join("log", "coverage_delete_error.log")
    File.write(log, "content")
    begin
      with_singleton_method(File, :delete, ->(*) { raise "delete" }) do
        sign_in @admin
        delete admin_delete_log_path, params: { log_file: "coverage_delete_error.log" }
        assert_match "Failed to delete", flash[:alert]
      end
    ensure
      File.delete(log) if File.exist?(log)
    end
    with_singleton_method(File, :open, ->(*) { raise "read" }) do
      assert_equal 0, controller.send(:get_log_content, "test.log").first[:line_number]
    end
  end

  test "admin maintenance success stores result and serves existing log" do
    with_instance_method(Admin::AdminController, :run_rake_task, ->(*) { { success: true } }) do
      sign_in @admin
      post admin_run_maintenance_task_path, params: { task_id: "slugs_check" }
      assert_match "completed successfully", flash[:notice]
    end

    log = Rails.root.join("log", "coverage_download.log")
    File.write(log, "downloadable")
    begin
      sign_in @admin
      get admin_maintenance_logs_path(format: :text, log_file: "coverage_download.log")
      assert_response :success
    ensure
      File.delete(log) if File.exist?(log)
    end
  end

  test "admin dangerous maintenance task requires confirmation" do
    original = Admin::AdminController::MAINTENANCE_TASKS
    Admin::AdminController.send(:remove_const, :MAINTENANCE_TASKS)
    Admin::AdminController.const_set(:MAINTENANCE_TASKS, original.merge("danger" => { dangerous: true, rake_task: "none", name: "Danger" }))
    begin
      sign_in @admin
      post admin_run_maintenance_task_path, params: { task_id: "danger" }
      assert_match "requires confirmation", flash[:alert]
    ensure
      Admin::AdminController.send(:remove_const, :MAINTENANCE_TASKS)
      Admin::AdminController.const_set(:MAINTENANCE_TASKS, original)
    end
  end

  test "admin run rake task covers json parsing and restoration" do
    controller = Admin::AdminController.new
    require "rake"
    require "rake/task"
    task = Rake::Task.define_task("admin:coverage_json") { puts 'JSON OUTPUT FOR ADMIN DASHBOARD: {"ok":true}' }
    result = controller.send(:run_rake_task, task.name)
    assert_equal true, result["ok"]
    task.reenable
    task = Rake::Task.define_task("admin:coverage_bad_json") { puts "JSON OUTPUT FOR ADMIN DASHBOARD: nope" }
    result = controller.send(:run_rake_task, task.name)
    assert_equal true, result[:success]
    task.reenable
    task = Rake::Task.define_task("admin:coverage_plain") { puts "plain" }
    assert_equal true, controller.send(:run_rake_task, task.name)[:success]
    assert_nil ENV["ADMIN_DASHBOARD"]
  end

  test "disk usage is read from df" do
    controller = Admin::AdminController.new
    df = "Filesystem Size Used Avail Capacity Mounted on\n/dev/disk1 100G 40G 60G 40% /\n"

    with_singleton_method(controller, :supported_platform_for_disk_usage?, true) do
      system("true")
      with_singleton_method(controller, :`, ->(*) { df }) do
        assert_equal({ total: "100G", used: "40G", available: "60G", usage_percent: 40 }, controller.send(:get_disk_usage))
      end
    end
  end

  test "admin dashboard covers optional stats and disk fallbacks" do
    controller = Admin::AdminController.new

    sign_in @admin
    get admin_root_path
    assert_response :success

    with_singleton_method(controller, :`, ->(*) { "header\n" }) do
      system("false")
      assert_equal({ status: "unsupported", platform: RUBY_PLATFORM }, controller.send(:get_disk_usage))
    end

    with_singleton_method(controller, :supported_platform_for_disk_usage?, false) do
      assert_equal({ status: "unsupported", platform: RUBY_PLATFORM }, controller.send(:get_disk_usage))
    end

    with_singleton_method(File, :exist?, true) do
      with_singleton_method(YAML, :load_file, ->(*_args, **_kwargs) { raise "bad config" }) do
        assert_equal [], controller.send(:recurring_tasks_from_config)
      end
    end
    with_singleton_method(Dir, :exist?, false) do
      assert_equal [], controller.send(:get_log_files)
    end
    system("true")
    with_singleton_method(controller, :`, ->(*) { "header\n" }) do
      assert_equal({ status: "unsupported", platform: RUBY_PLATFORM }, controller.send(:get_disk_usage))
    end
    stored_result = { task: "slugs_check", result: { success: true }, timestamp: Time.current }
    with_singleton_method(controller, :session, { last_task_result: stored_result }) do
      assert_equal [ stored_result ], controller.send(:get_task_results)
    end
  end

  def with_instance_method(klass, name, replacement)
    original = klass.instance_method(name)
    klass.define_method(name) { |*args| replacement.respond_to?(:call) ? replacement.call(*args) : replacement }
    yield
  ensure
    klass.define_method(name, original)
  end

  def with_singleton_method(object, name, replacement, &)
    implementation = replacement.respond_to?(:call) ? replacement : ->(*, **) { replacement }
    swap_method(object, name, implementation, &)
  end
end
