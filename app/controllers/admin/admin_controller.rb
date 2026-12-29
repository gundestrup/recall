# Base admin controller for administrative operations
# Provides common functionality for admin-specific controllers
class Admin::AdminController < ApplicationController
  LOG_CHUNK_BYTES = 1.megabyte

  # CanCanCan authorization - only admin can access all admin actions
  # This controller manages multiple resource types, so we use a before_action
  # to check admin role rather than load_and_authorize_resource.
  before_action :authorize_admin_access

  def index
    stats = ApplicationRecord.detailed_statistics
    assign_basic_variables(ApplicationRecord.basic_statistics)
    @top_card_creators = stats[:top_card_creators]
    @top_pile_creators = stats[:top_pile_creators]

    # Add health monitoring and background jobs status
    @health_status = get_health_status
    @background_jobs_status = get_background_jobs_status

    @database_stats = {
      size: get_database_size,
      connections: get_database_connections,
    }
    @system_stats = get_system_performance

    # Add scheduled tasks info from Solid Queue
    @scheduled_tasks = get_recurring_tasks

    # Add YJIT performance statistics
    @yjit_stats = get_yjit_stats
  end

  def yjit_performance
    @yjit_stats = get_yjit_stats
  end

  private

  def authorize_admin_access
    authorize! :access, :admin
  end

  def assign_basic_variables(stats)
    @total_categories = stats[:total_categories]
    @total_piles = stats[:total_piles]
    @total_cards = stats[:total_cards]
    @total_users = stats[:total_users]
  end

  def get_health_status
    connected = ActiveRecord::Base.connection.active?
    { status: connected ? "healthy" : "unhealthy", database: connected ? "connected" : "disconnected" }
  rescue => e
    { status: "error", database: "disconnected", error: e.message }
  end

  def get_background_jobs_status
    begin
      if defined?(SolidQueue)
        # Get Solid Queue statistics
        jobs_count = SolidQueue::Job.count
        failed_jobs_count = SolidQueue::FailedExecution.count
        processes_count = SolidQueue::Process.count

        status = if failed_jobs_count > 0
          "warning"
        elsif jobs_count > 0
          "active"
        else
          "idle"
        end

        {
          status: status,
          configured: true,
          jobs_count: jobs_count,
          failed_jobs_count: failed_jobs_count,
          processes_count: processes_count,
          version: SolidQueue::VERSION,
        }
      else
        { status: "not_configured", configured: false }
      end
    rescue => e
      { status: "error", configured: false, error: e.message }
    end
  end

  def get_recurring_tasks
    begin
      tasks = SolidQueue::RecurringTask.all.map do |task|
        { name: task.key, schedule: task.schedule, description: task.description }
      end
      tasks.presence || recurring_tasks_from_config
    rescue => e
      recurring_tasks_from_config
    end
  end

  def recurring_tasks_from_config
    config_file = Rails.root.join("config", "recurring.yml")
    return [] unless File.exist?(config_file)

    config = YAML.load_file(config_file)
    env_tasks = config[Rails.env] || {}
    env_tasks.map do |key, task|
      { name: key, schedule: task["schedule"], description: task["description"] || task["class"] }
    end
  rescue => e
    []
  end

  def get_database_size
    path = ActiveRecord::Base.connection_db_config.database
    ActiveSupport::NumberHelper.number_to_human_size(File.size(path)) if File.exist?(path)
  rescue StandardError
    nil
  end

  def get_database_connections
    begin
      # Use Active Record's adapter-independent connection pool statistics.
      ApplicationRecord.connection_pool.stat.fetch(:busy, 0)
    rescue => e
      0
    end
  end

  def get_system_performance
    begin
      # Get basic system performance metrics
      memory = get_memory_usage
      disk = get_disk_usage
      cpu = get_cpu_usage

      {
        memory: memory,
        disk: disk,
        cpu: cpu,
        timestamp: Time.current,
      }
    rescue => e
      { error: e.message, timestamp: Time.current }
    end
  end

  def get_memory_usage
    begin
      if File.exist?("/proc/meminfo")
        # Linux memory info
        meminfo = File.read("/proc/meminfo")
        total = meminfo.match(/MemTotal:\s+(\d+)/)[1].to_i / 1024 # MB
        available = meminfo.match(/MemAvailable:\s+(\d+)/)[1].to_i / 1024 # MB
        used = total - available

        {
          total_mb: total,
          used_mb: used,
          available_mb: available,
          usage_percent: (used.to_f / total * 100).round(1),
        }
      else
        # Fallback for non-Linux systems
        { status: "unsupported", platform: RUBY_PLATFORM }
      end
    rescue => e
      { error: e.message }
    end
  end

  def get_disk_usage
    begin
      # Get disk usage for the current directory
      if supported_platform_for_disk_usage?
        df_output = `df -h . 2>/dev/null`
        if $?.success?
          lines = df_output.split("\n")
          if lines.size > 1
            parts = lines[1].split(/\s+/)
            total = parts[1]
            used = parts[2]
            available = parts[3]
            usage_percent = parts[4].to_i

            return {
              total: total,
              used: used,
              available: available,
              usage_percent: usage_percent,
            }
          end
        end
      end

      { status: "unsupported", platform: RUBY_PLATFORM }
    rescue => e
      { error: e.message }
    end
  end

  def supported_platform_for_disk_usage?
    RUBY_PLATFORM =~ /linux|darwin/
  end

  def get_cpu_usage
    begin
      # Simple CPU load check
      if File.exist?("/proc/loadavg")
        loadavg = File.read("/proc/loadavg").split.first.to_f
        cpu_count = Etc.nprocessors

        {
          load_average: loadavg,
          cpu_count: cpu_count,
          load_percentage: (loadavg / cpu_count * 100).round(1),
        }
      else
        { status: "unsupported", platform: RUBY_PLATFORM }
      end
    rescue => e
      { error: e.message }
    end
  end

  def get_yjit_stats
    begin
      if defined?(RubyVM::YJIT)
        if RubyVM::YJIT.enabled?
          # Get current runtime stats
          current_stats = RubyVM::YJIT.runtime_stats

          {
            enabled: true,
            current: {
              ratio_in_yjit: (current_stats[:ratio_in_yjit].to_f * 100).round(1),
              compiled_iseq_count: current_stats[:compiled_iseq_count],
              compiled_block_count: current_stats[:compiled_block_count],
              invalidation_count: current_stats[:invalidation_count],
              code_size_mb: ((current_stats[:inline_code_size].to_i + current_stats[:outlined_code_size].to_i) / 1024.0 / 1024.0).round(2),
              live_page_count: current_stats[:live_page_count],
              freed_page_count: current_stats[:freed_page_count],
            },
          }
        else
          { enabled: false, message: "YJIT is available but not enabled" }
        end
      else
        { enabled: false, message: "YJIT not available in this Ruby version" }
      end
    rescue => e
      { enabled: false, error: e.message }
    end
  end

  # Maintenance tasks functionality
  MAINTENANCE_TASKS = {
    'slugs_generate' => {
      name: 'Generate FriendlyID Slugs',
      description: 'Generate missing slugs for all models (CategoryType, Category, Pile, Card)',
      rake_task: 'admin:slugs_generate',
      dangerous: false,
    },
    'slugs_check' => {
      name: 'Check Slug Status',
      description: 'Check current status of slugs across all models',
      rake_task: 'admin:slugs_check',
      dangerous: false,
    },
    'counter_culture_backfill_all' => {
      name: 'Backfill All Counters',
      description: 'Backfill all counter culture counters with current data',
      rake_task: 'backfill_counter_culture:backfill_all',
      dangerous: false,
    },
    'counter_culture_backfill_piles' => {
      name: 'Backfill Pile Counters',
      description: 'Backfill counter culture counters for piles only',
      rake_task: 'backfill_counter_culture:backfill_piles',
      dangerous: false,
    },
    'counter_culture_backfill_cards' => {
      name: 'Backfill Card Counters',
      description: 'Backfill counter culture counters for cards only',
      rake_task: 'backfill_counter_culture:backfill_cards',
      dangerous: false,
    },
  }.freeze

  public

  def maintenance
    @maintenance_tasks = MAINTENANCE_TASKS
    @task_results = get_task_results
    @log_files = get_log_files

    render "admin/maintenance/index"
  end

  def run_maintenance_task
    task_key = params[:task_id]
    task = MAINTENANCE_TASKS[task_key]

    if task.nil?
      redirect_back(fallback_location: admin_maintenance_path, alert: t("flash.admin_maintenance.invalid_task"))
      return
    end

    if task[:dangerous] && params[:confirm] != 'true'
      redirect_back(fallback_location: admin_maintenance_path, alert: t("flash.admin_maintenance.requires_confirmation"))
      return
    end

    begin
      # Run the rake task with admin dashboard flag for JSON output
      result = run_rake_task(task[:rake_task])

      # Store result for display
      store_task_result(task_key, result)

      redirect_to admin_maintenance_path, notice: t("flash.admin_maintenance.task_completed", name: task[:name])
    rescue => e
      redirect_to admin_maintenance_path, alert: t("flash.admin_maintenance.task_failed", name: task[:name], message: e.message)
    end
  end

  def maintenance_logs
    @log_files = get_log_files
    @selected_log = params[:log_file].presence || "development.log"
    unless safe_log_path(@selected_log)
      return head :not_found if request.format.text?

      @selected_log = "development.log"
    end
    @log_content = get_log_content(@selected_log)

    respond_to do |format|
      format.html { render "admin/maintenance/logs" }
      format.text do
        log_path = safe_log_path(@selected_log)
        if log_path && File.file?(log_path)
          send_file log_path,
            filename: @selected_log,
            type: 'text/plain',
            disposition: 'attachment'
        else
          head :not_found
        end
      end
    end
  end

  def truncate_log
    log_file = params[:log_file]

    log_path = safe_log_path(log_file)
    unless log_path
      redirect_back(fallback_location: admin_maintenance_logs_path, alert: t("flash.admin_maintenance.invalid_log"))
      return
    end

    unless File.file?(log_path)
      redirect_back(fallback_location: admin_maintenance_logs_path, alert: t("flash.admin_maintenance.log_missing"))
      return
    end

    begin
      # Truncate the log file
      File.write(log_path, '')
      redirect_to admin_maintenance_logs_path, notice: t("flash.admin_maintenance.log_truncated", name: log_file)
    rescue => e
      redirect_to admin_maintenance_logs_path, alert: t("flash.admin_maintenance.truncate_failed", message: e.message)
    end
  end

  def delete_log
    log_file = params[:log_file]

    log_path = safe_log_path(log_file)
    unless log_path
      redirect_back(fallback_location: admin_maintenance_logs_path, alert: t("flash.admin_maintenance.invalid_log"))
      return
    end

    # Prevent deletion of current log files
    current_logs = [ 'development.log', 'test.log', 'production.log' ]
    if current_logs.include?(log_file)
      redirect_back(fallback_location: admin_maintenance_logs_path, alert: t("flash.admin_maintenance.cannot_delete_current"))
      return
    end

    unless File.file?(log_path)
      redirect_back(fallback_location: admin_maintenance_logs_path, alert: t("flash.admin_maintenance.log_missing"))
      return
    end

    begin
      File.delete(log_path)
      redirect_to admin_maintenance_logs_path, notice: t("flash.admin_maintenance.log_deleted", name: log_file)
    rescue => e
      redirect_back(fallback_location: admin_maintenance_logs_path, alert: t("flash.admin_maintenance.delete_failed", message: e.message))
    end
  end

  private

  def run_rake_task(task_name)
    # Set environment variable for JSON output
    old_admin_dashboard = ENV.fetch('ADMIN_DASHBOARD', nil)
    ENV['ADMIN_DASHBOARD'] = 'true'

    begin
      # Capture output and run the task
      output = StringIO.new
      original_stdout = $stdout
      $stdout = output

      load_rake_tasks!
      task = Rake::Task[task_name]
      task.reenable # Rake#invoke only runs once per process; allow repeat clicks
      task.invoke

      $stdout = original_stdout
      output_string = output.string

      # Try to parse JSON output if available
      if output_string.include?('JSON OUTPUT FOR ADMIN DASHBOARD:')
        json_part = output_string.split('JSON OUTPUT FOR ADMIN DASHBOARD:').last.strip
        begin
          JSON.parse(json_part)
        rescue JSON::ParserError
          { output: output_string, success: true }
        end
      else
        { output: output_string, success: true }
      end
    ensure
      ENV['ADMIN_DASHBOARD'] = old_admin_dashboard
      $stdout = original_stdout
    end
  end

  RAKE_LOAD_MUTEX = Mutex.new

  # Rake is not loaded inside the web process; load the app's tasks on demand.
  def load_rake_tasks!
    RAKE_LOAD_MUTEX.synchronize do
      require "rake"
      Rails.application.load_tasks unless Rake::Task.task_defined?("admin:slugs_check")
    end
  end

  def store_task_result(task_key, result)
    # Store result in session for display
    # The session is a 4KB cookie: keep only a trimmed, string-only summary.
    output = result.is_a?(Hash) ? (result[:output] || result["output"] || result.to_json) : result.to_s
    session[:last_task_result] = {
      "task" => task_key,
      "result" => { "output" => output.to_s.truncate(1500) },
      "timestamp" => Time.current.iso8601,
    }
  end

  def get_task_results
    last = session[:last_task_result]
    return [] unless last

    pick = ->(key) { last[key.to_s] || last[key.to_sym] }
    timestamp = pick.(:timestamp)
    timestamp = Time.zone.parse(timestamp) if timestamp.is_a?(String)

    [ { task: pick.(:task), result: pick.(:result), timestamp: timestamp || Time.current } ]
  end

  def get_log_files
    log_dir = Rails.root.join('log')
    return [] unless Dir.exist?(log_dir)

    Dir.glob(File.join(log_dir, "*.log")).filter_map do |file|
      log_path = safe_log_path(File.basename(file))
      next unless log_path && File.file?(log_path)

      {
        name: File.basename(file),
        size: File.size(log_path),
        modified: File.mtime(log_path),
        path: log_path.to_s,
      }
    end.sort_by { |f| f[:name] }
  end

  def get_log_content(log_file, lines = 100)
    log_path = safe_log_path(log_file)
    return [] unless log_path && File.file?(log_path)

    # Get last N lines from log file
    begin
      total, tail = read_log_tail(log_path, lines)

      # Newest line first
      tail.reverse.map.with_index do |line, index|
        {
          line_number: total - index,
          content: line.chomp,
          timestamp: extract_timestamp(line),
        }
      end
    rescue => e
      [ { content: "Error reading log file: #{e.message}", line_number: 0, timestamp: nil } ]
    end
  end

  # Returns the number of lines and the last ones. Logs can be very large, so this counts in chunks and
  # keeps only the last megabyte in memory.
  def read_log_tail(log_path, lines)
    File.open(log_path, "rb") do |file|
      buffer = "".b
      line_breaks = 0
      line_breaks += buffer.count("\n") while file.read(LOG_CHUNK_BYTES, buffer)

      start = [ file.size - LOG_CHUNK_BYTES, 0 ].max
      file.seek(start)
      tail = file.read.to_s.force_encoding(Encoding::UTF_8).scrub.lines
      line_breaks += 1 if tail.any? && !tail.last.end_with?("\n")
      tail.shift if start.positive? && tail.many? # The first line is probably cut in half.

      [ line_breaks, tail.last(lines) ]
    end
  end

  def extract_timestamp(line)
    # Try to extract timestamp from common log formats
    # Rails format: [2025-01-01T12:00:00.123456 #12345]
    match = line.match(/\[(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})/)
    match ? Time.parse(match[1]) : nil
  rescue
    nil
  end

  def safe_log_path(log_file)
    return unless log_file.is_a?(String) && File.basename(log_file) == log_file && File.extname(log_file) == ".log"

    log_directory = Rails.root.join("log").realpath
    path = log_directory.join(log_file)
    return path unless path.exist?

    resolved_path = path.realpath
    return unless resolved_path.dirname == log_directory

    resolved_path
  rescue Errno::ENOENT, Errno::EACCES
    path
  end
end
