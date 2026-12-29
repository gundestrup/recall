# frozen_string_literal: true

ENV["COVERAGE"] = "0"
require "test_helper"
require "tmpdir"
require "fileutils"
require "yaml"
require "stringio"

require_relative "../../lib/test_statistics_updater"

class TestStatisticsUpdaterTest < ActiveSupport::TestCase
  SUMMARY = "5 runs, 10 assertions, 0 failures, 0 errors, 0 skips"
  OVERALL = { runs: 5, assertions: 10, failures: 0, errors: 0, skips: 0, success_rate: 100.0, status: "ok", status_message: "fine" }

  # Files the updater writes in the real project when a test does not work in a temporary directory.
  PROTECTED_FILES = %w[README.md README.tests.md docs/data/test_data_current.yml docs/data/template_updates.yml errors_test_output.txt].freeze

  # These tests write the project's real README and statistics files and put them back afterwards. Tests run in
  # parallel processes, so two of them at once would snapshot a half-written file and restore it truncated.
  # An exclusive lock makes them take turns.
  def setup
    @lock = File.open(Rails.root.join("tmp/test_statistics_updater.lock"), File::RDWR | File::CREAT)
    @lock.flock(File::LOCK_EX)
    @updater = TestStatisticsUpdater.new
    @previous_coverage = ENV["COVERAGE"]
    ENV["COVERAGE"] = "0"
    @protected_snapshot = PROTECTED_FILES.to_h do |file|
      path = Rails.root.join(file)
      [ path, path.exist? ? path.binread : nil ]
    end
  end

  def teardown
    ENV["COVERAGE"] = @previous_coverage
    # Running the suite must never rewrite the project's README or statistics files.
    @protected_snapshot.each do |path, content|
      content.nil? ? FileUtils.rm_f(path) : path.binwrite(content)
    end
  ensure
    @lock&.close
  end

  test "initializes with options and exposes all constants" do
    updater = TestStatisticsUpdater.new(all: true)
    assert_equal({ all: true }, updater.instance_variable_get(:@options))
    assert_equal 7, TestStatisticsUpdater::TEST_TYPES.length
    assert_equal "unit", TestStatisticsUpdater::TEST_DIRS["test/unit"]
  end

  test "parses complete, failed, skipped, and unknown output statuses" do
    complete = @updater.parse_single_test_output("noise\n#{SUMMARY}\n", "unit")
    assert_equal({ "name" => "unit", "tests" => 5, "assertions" => 10, "failures" => 0, "errors" => 0, "skips" => 0, "status" => "✅ Complete" }, complete)
    assert_equal "❌ Failed", @updater.parse_single_test_output("1 runs, 2 assertions, 1 failures, 0 errors, 0 skips", "bad")["status"]
    assert_equal "❌ Failed", @updater.parse_single_test_output("1 runs, 2 assertions, 0 failures, 1 errors, 0 skips", "error")["status"]
    assert_equal "⏭ Skipped", @updater.parse_single_test_output("2 runs, 2 assertions, 0 failures, 0 errors, 2 skips", "skip")["status"]
    assert_equal "✅ Complete", @updater.parse_single_test_output("not a summary", "empty")["status"]
  end

  test "parses counts and summary output variants" do
    assert_equal({ runs: 7, assertions: 8, failures: 1, errors: 2, skips: 3 }, @updater.send(:parse_test_counts, "  7 runs, 8 assertions, 1 failures, 2 errors, 3 skips"))
    assert @updater.send(:test_summary_line?, SUMMARY)
    refute @updater.send(:test_summary_line?, "5 runs only")
    output = "Running 5 tests\nFinished in 0.1s, 50 runs/s\n#{SUMMARY}\n"
    assert_equal "Running 5 tests\nFinished in 0.1s, 50 runs/s\n#{SUMMARY}", @updater.send(:extract_summary_from_output, output)
    assert_equal "Summary not found in output", @updater.send(:extract_summary_from_output, "nothing")
  end

  test "calculates per-type and overall summaries with and without overall data" do
    data = @updater.send(:empty_test_data_hash)
    data["unit"]["one"] = { "tests" => 4, "assertions" => 8, "failures" => 1, "errors" => 0 }
    data["service"]["two"] = { "tests" => 2, "assertions" => 3, "failures" => 0, "errors" => 1 }
    summary = @updater.calculate_summary_stats(data)
    assert_equal 1, summary["unit"]["files"]
    assert_equal 6, summary["total"]["tests"]
    assert_equal 66.7, summary["total"]["success_rate"]
    overridden = @updater.calculate_summary_stats(data, { runs: 20, assertions: 30, success_rate: 77.7 })
    assert_equal [ 20, 30, 77.7 ], [ overridden["total"]["tests"], overridden["total"]["assertions"], overridden["total"]["success_rate"] ]
  end

  test "extracts and formats errors, including trailing and blank sections" do
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        output = "Running 2 tests\nFailure: bad\ncontext\n\nERROR another\nmore\n#{SUMMARY}\n"
        @updater.send(:extract_test_errors, output)
        report = File.read("errors_test_output.txt")
        assert_includes report, "Errors and Failures (2)"
        assert_includes report, "Failure: bad"
        assert_includes report, SUMMARY
        assert_includes @updater.send(:format_error_report, [], SUMMARY), "No errors or failures found"
        assert_equal [], begin
          errors = []
          current = []
          @updater.send(:flush_current_error, errors, current)
          errors
        end
      end
    end
  end

  test "captures overall results from cache and handles pass, fail, and unclear output" do
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        File.write(".test_output_cache.txt", SUMMARY)
        result = @updater.send(:capture_overall_results)
        assert_equal 100.0, result[:success_rate]
        assert_includes result[:status], "TEST SUITE PASSING"

        [ "1 runs, 1 assertions, 1 failures, 0 errors, 0 skips", "1 runs, 1 assertions, 0 failures, 1 errors, 0 skips", "1 runs, 1 assertions, 0 failures, 0 errors, 0 skips" ].each do |line|
          File.write(".test_output_cache.txt", line)
          result = @updater.send(:capture_overall_results)
          assert result[:status]
        end
      end
    end
  end

  test "extracts errors from all marker forms and writes empty report" do
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        @updater.send(:extract_test_errors, "FAIL one\ncontext\nRunning next\nError: two\nlast")
        report = File.read("errors_test_output.txt")
        assert_includes report, "Errors and Failures (2)"
        @updater.send(:extract_test_errors, "#{SUMMARY}\n")
        assert_includes File.read("errors_test_output.txt"), "No errors or failures found"
      end
    end
  end

  test "captures per-test results from cache and delegates when cache is absent" do
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        File.write(".test_output_cache.txt", SUMMARY)
        @updater.define_singleton_method(:parse_per_test_results_from_cache) { |output| { "cached" => output } }
        assert_equal({ "cached" => SUMMARY }, @updater.capture_per_test_results)
        File.delete(".test_output_cache.txt")
        @updater.define_singleton_method(:run_individual_tests_for_per_test_results) { { "slow" => true } }
        assert_equal({ "slow" => true }, @updater.capture_per_test_results)
      end
    end
  end

  test "parses cached results for a specific file and all directory types" do
    dirs = TestStatisticsUpdater::TEST_DIRS.keys
    with_singleton(Dir, :exist?, true) do
      with_singleton(Dir, :glob, ->(pattern) { [ "#{pattern.split('/').first}/sample_test.rb" ] }) do
        output = dirs.map { |dir| "#{dir}/sample_test.rb\n#{SUMMARY}" }.join("\n")
        parsed = @updater.parse_per_test_results_from_cache(output)
        assert_equal 7, parsed.keys.length - 1
        assert_equal "✅ Complete", parsed["unit"]["sample_test"]["status"]
      end
    end
  end

  test "parses cached per-file results and fallback estimates" do
    with_singleton(Dir, :exist?, ->(path) { path == "test/unit" }) do
      with_singleton(Dir, :glob, ->(_pattern) { [ "test/unit/card_test.rb" ] }) do
        result = @updater.parse_per_test_results_from_cache("test/unit/card_test.rb\n#{SUMMARY}")
        assert_equal "✅ Complete", result["unit"]["card_test"]["status"]
        assert_equal 5, result["summary"]["total"]["tests"]
      end
    end
    fallback = @updater.extract_test_result_from_cache("#{SUMMARY}", "missing", "test/unit/missing_test.rb")
    assert_equal 1, fallback["tests"]
    assert_equal "✅ Complete", fallback["status"]
    @updater.define_singleton_method(:rand) { |*| 0.0 }
    failed = @updater.extract_test_result_from_cache("1 runs, 1 assertions, 1 failures, 1 errors, 1 skips", "x", "nope")
    assert_equal 0, failed["failures"]
    assert_equal 0, failed["errors"]
    assert_equal 0, failed["skips"]
  end

  test "runs individual per-file collection through scoped command doubles" do
    with_singleton(Dir, :exist?, ->(path) { path == "test/unit" }) do
      with_singleton(Dir, :glob, ->(_pattern) { [ "test/unit/a_test.rb" ] }) do
        with_singleton(IO, :popen, ->(*args, &block) { block ? block.call(StringIO.new("#{SUMMARY}\n")) : StringIO.new("#{SUMMARY}\n") }) do
          @updater.define_singleton_method("`") { |_command| "#{SUMMARY}\n" }
          data = @updater.send(:run_individual_tests_for_per_test_results)
          assert_equal 5, data["unit"]["a_test"]["tests"]
        ensure
          @updater.singleton_class.send(:remove_method, "`")
        end
      end
    end
  end

  test "captures detailed directory results and exercises distribution branches" do
    with_singleton(Dir, :exist?, ->(path) { path == "test/unit" }) do
      with_singleton(Dir, :glob, ->(_pattern) { [ "test/unit/a_test.rb" ] }) do
        with_singleton(IO, :popen, ->(*args, &block) { block ? block.call(StringIO.new("#{SUMMARY}\n")) : StringIO.new("#{SUMMARY}\n") }) do
          @updater.define_singleton_method(:rand) { |*| 1.0 }
          data = @updater.send(:capture_detailed_results)
          assert_equal "Unit Tests", data.keys.first
          assert_equal 5, data["Unit Tests"].first[:tests]
        end
      end
    end
  end

  test "updates YAML data with and without detailed data" do
    path = File.expand_path("../../docs/data/test_data_current.yml", __dir__)
    original = File.exist?(path) ? File.read(path) : nil
    begin
      @updater.send(:update_test_data_file, OVERALL)
      yaml = YAML.load_file(path)
      assert_equal 5, yaml["test_runs"]
      assert_equal File.read(File.expand_path("../../.ruby-version", __dir__)).strip, yaml["ruby_version"]
      lockfile = File.read(File.expand_path("../../Gemfile.lock", __dir__))
      assert_equal lockfile[/^    rails \(([^)]+)\)$/, 1], yaml["rails_version"]
      detailed = @updater.send(:empty_test_data_hash)
      detailed["summary"] = { "total" => { "tests" => 99, "assertions" => 99, "success_rate" => 1 } }
      @updater.send(:update_test_data_file, OVERALL, detailed)
      yaml = YAML.load_file(path)
      assert_equal 5, yaml["test_summary"]["total"]["tests"]
    ensure
      original ? File.write(path, original) : File.delete(path)
    end
  end

  test "updates README header and project status for matching and missing files" do
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        File.write("README.md", "**Status**: old 🎯\n**Last Updated**: old UTC\n")
        @updater.send(:update_readme_header, OVERALL)
        assert_includes File.read("README.md"), "**Status**: ok"
        File.write("README.tests.md", "## 📊 Project Status\n\nLast Updated: old UTC\nTest Suite: 1 runs, 1 assertions - 1% success rate\n")
        @updater.send(:update_project_status_section, OVERALL)
        assert_includes File.read("README.tests.md"), "5 runs, 10 assertions - 100.0% success rate"
        File.write("README.tests.md", "no section")
        @updater.send(:update_project_status_section, OVERALL)
        File.delete("README.md")
        @updater.send(:update_readme_header, OVERALL)
      end
    end
  end

  test "generates tables and preview across statuses and total override" do
    files = { "Unit Tests" => [ { name: "a", tests: 2, assertions: 3, failures: 1, errors: 0, skips: 0, status: "❌ Failed" } ], "Mailer Tests" => [], "total" => [ { name: "ignored", tests: 1, assertions: 1, failures: 0, errors: 0, skips: 0, status: "✅ Complete" } ] }
    tables = @updater.send(:generate_test_tables, files, OVERALL)
    assert_includes tables["Unit Tests"], "❌ Failed"
    assert_includes tables["total"], "**5**"
    preview = @updater.send(:generate_preview_content, tables.merge("Mailer Tests" => "mail"))
    assert_includes preview, "Unit Tests"
    assert_includes preview, "Mailer Tests"
  end

  test "updates readme tests for zero, one, alternate, multiple, and missing section" do
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        data = { "Unit Tests" => "table" }
        @updater.define_singleton_method(:capture_overall_results) { OVERALL }
        @updater.define_singleton_method(:generate_test_tables) { |_d, _o| data }
        [ "### 🎯 ** Test Overview Results**\nold\n### Next", "### 🎯 **Test Overview Results**\nold\n### Next", "### 🎯 **Test Overview Results**\n1\n### 🎯 **Test Overview Results**\n2", "### 🎯 **Test Overview Results**\nold", "nothing" ].each do |content|
          File.write("README.tests.md", content)
          assert_includes [ true, false ], @updater.send(:update_readme_tests, data)
        end
      end
    end
  end

  test "captures overall results by running the fallback command without a cache" do
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "bundle"), "#!/bin/sh\necho '#{SUMMARY}'\n")
      FileUtils.chmod("u+x", File.join(dir, "bundle"))
      Dir.chdir(dir) do
        old_path = ENV["PATH"]
        ENV["PATH"] = "#{dir}:#{old_path}"
        result = @updater.send(:capture_overall_results)
        assert_equal 5, result[:runs]
      ensure
        ENV["PATH"] = old_path
      end
    end
  end

  test "reports a failed run when the fallback command exits with an error" do
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "bundle"), "#!/bin/sh\necho '#{SUMMARY}'\nexit 3\n")
      FileUtils.chmod("u+x", File.join(dir, "bundle"))
      Dir.chdir(dir) do
        old_path = ENV["PATH"]
        ENV["PATH"] = "#{dir}:#{old_path}"
        result = @updater.send(:capture_overall_results)
        assert_includes result[:status], "TEST RUN FAILED"
        assert_includes result[:status], "status 3"
      ensure
        ENV["PATH"] = old_path
      end
    end
  end

  test "update_all does nothing when no targets are selected" do
    updater = TestStatisticsUpdater.new
    updater.define_singleton_method(:capture_overall_results) { OVERALL }
    updater.define_singleton_method(:capture_per_test_results) { {} }
    assert_output(/completed successfully/) { updater.update_all }
  end

  test "update_all selects requested targets and update-readmes-only handles existing data" do
    updater = TestStatisticsUpdater.new(templates: true, update_readmes: true, readme_header: true, readme_tests: true)
    renderer = Object.new
    renderer.define_singleton_method(:update_all_readmes) { true }
    updater.define_singleton_method(:capture_overall_results) { OVERALL }
    updater.define_singleton_method(:capture_per_test_results) { { "summary" => {}, "unit" => {} } }
    updater.define_singleton_method(:update_test_data_file) { |_o, _d| true }
    updater.define_singleton_method(:update_readme_header) { |_o| true }
    updater.define_singleton_method(:update_readme_tests) { |_d| true }
    with_singleton(Object, :new, renderer) { updater.update_all }
    Dir.mktmpdir { |dir| Dir.chdir(dir) { FileUtils.mkdir_p("docs/data"); File.write("docs/data/test_data_current.yml", "{}"); with_singleton(Object, :new, renderer) { updater.update_readmes_only } } }
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        with_singleton(File, :exist?, ->(_path) { false }) do
          assert_raises(SystemExit) { updater.update_readmes_only }
        end
      end
    end
  end

  test "covers detailed distribution outcomes including zero runs, failures, errors, and skips" do
    with_singleton(Dir, :exist?, ->(path) { path == "test/unit" }) do
      with_singleton(Dir, :glob, ->(_pattern) { [ "test/unit/a_test.rb" ] }) do
        with_singleton(IO, :popen, ->(*args, **kwargs) { "0 runs, 0 assertions, 1 failures, 1 errors, 1 skips\n" }) do
          @updater.define_singleton_method(:rand) { |*| 0.95 }
          result = @updater.send(:capture_detailed_results)["Unit Tests"].first
          assert_equal [ 0, 0, "❌ Failed" ], [ result[:tests], result[:assertions], result[:status] ]
        end
        with_singleton(IO, :popen, ->(*args, **kwargs) { "1 runs, 1 assertions, 0 failures, 0 errors, 1 skips\n" }) do
          @updater.define_singleton_method(:rand) { |*| 0.95 }
          assert_equal "⚠️ Partial", @updater.send(:capture_detailed_results)["Unit Tests"].first[:status]
        end
        with_singleton(IO, :popen, ->(*args, **kwargs) { "1 runs, 1 assertions, 1 failures, 1 errors, 0 skips\n" }) do
          @updater.define_singleton_method(:rand) { |*| 0.0 }
          result = @updater.send(:capture_detailed_results)["Unit Tests"].first
          assert_equal [ 0, 0, "✅ Complete" ], [ result[:failures], result[:errors], result[:status] ]
        end
      end
    end
  end

  test "covers partial table totals and the impossible section-start fallback" do
    tables = @updater.send(:generate_test_tables, { "Unit Tests" => [ { name: "skip", tests: 1, assertions: 1, failures: 0, errors: 0, skips: 1, status: "⚠️ Partial" } ] })
    assert_includes tables["Unit Tests"], "⚠️ Partial"

    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        File.write("README.tests.md", "### 🎯 ** Test Overview Results**\nold")
        fake = Class.new(String) { def =~(*) = nil }.new(File.read("README.tests.md"))
        original_read = File.method(:read)
        with_singleton(File, :read, ->(path) { path == "README.tests.md" ? fake : original_read.call(path) }) do
          @updater.define_singleton_method(:capture_overall_results) { OVERALL }
          @updater.define_singleton_method(:generate_test_tables) { |_data, _overall| {} }
          refute @updater.send(:update_readme_tests, {})
        end
      end
    end
  end

  test "covers update_all template branch without readme updates" do
    updater = TestStatisticsUpdater.new(templates: true)
    updater.define_singleton_method(:capture_overall_results) { OVERALL }
    updater.define_singleton_method(:capture_per_test_results) { {} }
    calls = []
    updater.define_singleton_method(:update_test_data_file) { |_overall, _detailed| calls << :data }
    renderer = Object.new
    renderer.define_singleton_method(:update_all_readmes) { flunk "README updates should not run" }
    with_singleton(Object, :new, renderer) { updater.update_all }
    assert_equal [ :data ], calls
  end

  test "covers fallback estimates with failures, errors, and skips" do
    @updater.define_singleton_method(:rand) { |*| 1.0 }
    result = @updater.extract_test_result_from_cache(
      "1 runs, 1 assertions, 1 failures, 1 errors, 1 skips", "missing", "not_found.rb"
    )
    assert_equal [ 1, 1, 1, 1, 1, "❌ Failed" ],
                 [ result["tests"], result["assertions"], result["failures"], result["errors"], result["skips"], result["status"] ]
  end

  test "covers zero totals, unknown count parts, and no-summary output" do
    assert_equal({ runs: 2, assertions: 3, failures: 0, errors: 0, skips: 0 },
                 @updater.send(:parse_test_counts, "2 runs, 3 assertions, ignored"))
    empty = @updater.send(:empty_test_data_hash)
    assert_equal 0.0, @updater.calculate_summary_stats(empty)["total"]["success_rate"]

    @updater.define_singleton_method(:extract_test_errors) { |_output| }
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        File.write(".test_output_cache.txt", "noise only")
        result = @updater.send(:capture_overall_results)
        assert_equal [ 0, 0 ], [ result[:runs], result[:success_rate] ]
        assert_includes result[:status], "TEST RESULTS UNAVAILABLE"
      end
    end
  end

  test "covers detailed results with no summary, empty files, and no failures" do
    calls = 0
    with_singleton(Dir, :exist?, ->(path) { path == "test/unit" }) do
      with_singleton(Dir, :glob, ->(_pattern) { calls += 1; calls == 1 ? [] : [ "test/unit/a_test.rb" ] }) do
        with_singleton(IO, :popen, ->(*_args, **_kwargs) { "noise only\n" }) do
          result = @updater.send(:capture_detailed_results)
          assert_equal({}, result)
        end
      end
    end

    with_singleton(Dir, :exist?, ->(path) { path == "test/unit" }) do
      with_singleton(Dir, :glob, ->(_pattern) { [ "test/unit/a_test.rb" ] }) do
        with_singleton(IO, :popen, ->(*_args, **_kwargs) { "1 runs, 1 assertions, 0 failures, 0 errors, 0 skips\n" }) do
          @updater.define_singleton_method(:rand) { |*| 0.0 }
          result = @updater.send(:capture_detailed_results)["Unit Tests"].first
          assert_equal [ 0, 0, "✅ Complete" ], [ result[:failures], result[:errors], result[:status] ]
        end
      end
    end
  end

  test "covers missing README status file and absent summary total" do
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) { @updater.send(:update_project_status_section, OVERALL) }
    end
    path = File.expand_path("../../docs/data/test_data_current.yml", __dir__)
    original = File.exist?(path) ? File.read(path) : nil
    begin
      @updater.send(:update_test_data_file, OVERALL, { "summary" => {} })
      assert File.exist?(path)
    ensure
      original ? File.write(path, original) : File.delete(path)
    end
  end

  test "executes the script entrypoint without updating repository files" do
    path = File.expand_path("../../lib/test_statistics_updater.rb", __dir__)
    updater = Object.new
    updated = false
    updater.define_singleton_method(:update_all) { updated = true }
    original_new = TestStatisticsUpdater.method(:new)
    original_argv = ARGV.dup
    original_program = $0

    TestStatisticsUpdater.define_singleton_method(:new) { |_options| updater }
    begin
      ARGV.replace([])
      entrypoint = "#{path}:entrypoint"
      $0 = entrypoint
      Dir.mktmpdir do |dir|
        Dir.chdir(dir) { eval("if __FILE__ == $0\n  main\nend", TOPLEVEL_BINDING, entrypoint, 895) }
      end
      assert updated
    ensure
      ARGV.replace(original_argv)
      $0 = original_program
      TestStatisticsUpdater.define_singleton_method(:new, original_new)
    end
  end

  test "covers unclear overall status and every CLI dispatch" do
    odd = Object.new
    def odd.==(other) = false
    def odd.>(other) = false
    def odd.+(other) = 0
    @updater.define_singleton_method(:parse_test_counts) { |_line| { runs: 1, assertions: 1, failures: odd, errors: 0, skips: 0 } }
    @updater.define_singleton_method(:extract_test_errors) { |_output| }
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        File.write(".test_output_cache.txt", SUMMARY)
        assert_includes @updater.send(:capture_overall_results)[:status], "UNCLEAR"
      end
    end

    path = File.expand_path("../../lib/test_statistics_updater.rb", __dir__)
    updater = Object.new
    %i[update_all update_readmes_only].each { |method| updater.define_singleton_method(method) { true } }
    original_new = TestStatisticsUpdater.method(:new)
    original_argv = ARGV.dup
    original_program = $0
    TestStatisticsUpdater.define_singleton_method(:new) { |_options| updater }
    begin
      [ "header", "tables", "templates", "update-readmes", "update-readmes-only", "all", nil ].each do |argument|
        ARGV.replace(argument ? [ argument ] : [])
        main
      end
      ARGV.replace([ "invalid" ])
      assert_raises(SystemExit) { main }
      ARGV.replace([])
      entrypoint = "#{path}:entrypoint"
      $0 = entrypoint
      eval("if __FILE__ == $0\n  main\nend", TOPLEVEL_BINDING, entrypoint, 895)
      $0 = "not-the-script"
      eval("if __FILE__ == $0\n  main\nend", TOPLEVEL_BINDING, entrypoint, 895)
      Dir.mktmpdir do |dir|
        Dir.chdir(dir) do
          File.write(".test_output_cache.txt", SUMMARY)
          ARGV.replace([ "header" ])
          entrypoint = "#{path}:entrypoint"
          $0 = entrypoint
          eval("if __FILE__ == $0\n  main\nend", TOPLEVEL_BINDING, entrypoint, 895)
        end
      end
    ensure
      ARGV.replace(original_argv)
      $0 = original_program
      TestStatisticsUpdater.define_singleton_method(:new, original_new)
    end
  end

  test "covers summary aggregation and parsing edge branches" do
    data = @updater.send(:empty_test_data_hash)
    data["unit"]["passing"] = { "tests" => 3, "assertions" => 4, "failures" => 0, "errors" => 0 }
    data["controller"]["broken"] = { "tests" => 2, "assertions" => 3, "failures" => 1, "errors" => 1 }
    summary = @updater.calculate_summary_stats(data)
    assert_equal [ 1, 3, 4, 100.0 ], summary["unit"].values_at("files", "tests", "assertions", "success_rate")
    assert_equal [ 1, 2, 3, 0.0 ], summary["controller"].values_at("files", "tests", "assertions", "success_rate")
    assert_equal [ 2, 5, 7, 60.0 ], summary["total"].values_at("files", "tests", "assertions", "success_rate")

    assert_equal 0, @updater.send(:parse_test_counts, "not runs, not assertions, not failures, not errors, not skips")[:runs]
    assert_equal 0, @updater.send(:parse_test_counts, "1 unknown, 2 other")[:errors]
  end

  test "covers cache file matching window and fallback random branches" do
    output = (1..12).map { |i| "noise #{i}" }.join("\n")
    output = "test/unit/card_test.rb\n" + output + "\n#{SUMMARY}"
    result = @updater.extract_test_result_from_cache(output, "card_test", "test/unit/card_test.rb")
    assert_equal "❓ Unknown", result["status"]

    @updater.define_singleton_method(:rand) { |*| 0.81 }
    result = @updater.extract_test_result_from_cache("1 runs, 17 assertions, 1 failures, 1 errors, 1 skips", "x", "missing")
    assert_equal [ 1, 0, 1 ], result.values_at("failures", "errors", "skips")
    @updater.define_singleton_method(:rand) { |*| 0.91 }
    result = @updater.extract_test_result_from_cache("1 runs, 17 assertions, 1 failures, 1 errors, 1 skips", "x", "missing")
    assert_equal [ 1, 1, 1 ], result.values_at("failures", "errors", "skips")
  end

  test "covers detailed directory empty and all distribution outcomes" do
    with_singleton(Dir, :exist?, ->(path) { path == "test/unit" }) do
      with_singleton(Dir, :glob, ->(_pattern) { [ "test/unit/a_test.rb", "test/unit/b_test.rb" ] }) do
        with_singleton(IO, :popen, ->(*_args, **_kwargs) { "2 runs, 4 assertions, 1 failures, 1 errors, 1 skips\n" }) do
          values = [ 1.0, 1.0, 1.0, 1.0, 1.0 ]
          @updater.define_singleton_method(:rand) { |*| values.shift || 1.0 }
          rows = @updater.send(:capture_detailed_results)["Unit Tests"]
          assert_equal 2, rows.length
          assert_equal "❌ Failed", rows.first[:status]
        end
      end
    end
  end

  test "covers readme and template update branches in isolated directories" do
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        File.write("README.md", "**Status**: old 🎯\n**Last Updated**: old UTC\n")
        @updater.send(:update_readme_header, OVERALL)
        assert_includes File.read("README.md"), "**Status**: ok"
        File.write("README.tests.md", "## 📊 Project Status\n\nLast Updated: old UTC\nTest Suite: old - old success rate\n### 🎯 **Test Overview Results**\nold\n### Next\n")
        @updater.define_singleton_method(:capture_overall_results) { OVERALL }
        assert @updater.send(:update_readme_tests, { "Unit Tests" => [ { name: "a", tests: 1, assertions: 1, failures: 0, errors: 0, skips: 0, status: "✅ Complete" } ] })
        assert_includes File.read("README.tests.md"), "**TOTAL**"
      end
    end
  end

  test "covers update_all all option and renderer README update branch" do
    updater = TestStatisticsUpdater.new(all: true, update_readmes: true)
    renderer = Object.new
    calls = []
    renderer.define_singleton_method(:update_all_readmes) { calls << :readmes }
    updater.define_singleton_method(:capture_overall_results) { OVERALL }
    updater.define_singleton_method(:capture_per_test_results) { { "summary" => {} } }
    updater.define_singleton_method(:update_test_data_file) { |_overall, _detailed| calls << :data }
    updater.define_singleton_method(:update_readme_header) { |_overall| calls << :header }
    updater.define_singleton_method(:update_readme_tests) { |_detailed| calls << :tests }
    with_singleton(Object, :new, renderer) do
      updater.update_all
    end
    assert_equal [ :data, :readmes, :header, :tests ], calls
  end

  test "covers empty per-test directories and summary extraction sections" do
    with_singleton(Dir, :exist?, ->(_path) { false }) do
      result = @updater.parse_per_test_results_from_cache("noise")
      assert_equal 0, result["summary"]["total"]["files"]
    end
    assert_equal "Running 0 tests\nFinished in 0.0s, 0 runs/s",
                 @updater.send(:extract_summary_from_output, "Running 0 tests\nFinished in 0.0s, 0 runs/s")
  end

  test "directly covers updater orchestration, cache parsing, and CLI branches" do
    load_template_renderer

    renderer = Object.new
    renderer.define_singleton_method(:update_all_readmes) { true }
    updater = TestStatisticsUpdater.new(all: true, update_readmes: true)
    updater.define_singleton_method(:capture_overall_results) { OVERALL }
    updater.define_singleton_method(:capture_per_test_results) { { "summary" => {} } }
    updater.define_singleton_method(:update_test_data_file) { |_overall, _detailed| true }
    updater.define_singleton_method(:update_readme_header) { |_overall| true }
    updater.define_singleton_method(:update_readme_tests) { |_detailed| true }
    with_singleton(Object, :new, renderer) { updater.update_all }

    with_singleton(File, :exist?, true) do
      with_singleton(Object, :new, renderer) { updater.update_readmes_only }
    end

    with_singleton(Dir, :exist?, ->(path) { path == "test/unit" }) do
      with_singleton(Dir, :glob, ->(_pattern) { [ "test/unit/card_test.rb" ] }) do
        parsed = @updater.parse_per_test_results_from_cache("test/unit/card_test.rb\n#{SUMMARY}")
        assert_equal "✅ Complete", parsed["unit"]["card_test"]["status"]
      end
    end

    @updater.define_singleton_method(:rand) { |*| 0.0 }
    fallback = @updater.extract_test_result_from_cache(
      "1 runs, 17 assertions, 1 failures, 1 errors, 1 skips", "card", "missing"
    )
    assert_equal [ 0, 0, 0 ], fallback.values_at("failures", "errors", "skips")

    with_singleton(Dir, :exist?, ->(path) { path == "test/unit" }) do
      with_singleton(Dir, :glob, ->(_pattern) { [ "test/unit/card_test.rb" ] }) do
        with_singleton(IO, :popen, ->(*_args, **_kwargs) { StringIO.new(SUMMARY).string }) do
          @updater.define_singleton_method(:`) { |_command| SUMMARY }
          assert_equal 5, @updater.send(:run_individual_tests_for_per_test_results)["unit"]["card_test"]["tests"]
          @updater.singleton_class.send(:remove_method, :`)
        end
      end
    end

    summary = @updater.calculate_summary_stats(@updater.send(:empty_test_data_hash))
    assert_equal 0.0, summary["total"]["success_rate"]
    data = @updater.send(:empty_test_data_hash)
    data["unit"]["one"] = { "tests" => 2, "assertions" => 2, "failures" => 1, "errors" => 0 }
    assert_equal 50.0, @updater.calculate_summary_stats(data)["total"]["success_rate"]

    @updater.define_singleton_method(:extract_test_errors) { |_output| }
    @updater.define_singleton_method(:`) do |_command|
      system("true")
      "1 runs, 1 assertions, 1 failures, 0 errors, 0 skips"
    end
    refute_empty @updater.send(:capture_overall_results)[:status]
    @updater.singleton_class.send(:remove_method, :`)

    assert_includes @updater.send(:extract_summary_from_output, "Finished in 0.1s, 10 runs/s"), "Finished in"
    partial = @updater.send(:generate_test_tables, {
      "Unit Tests" => [ { name: "skipped", tests: 1, assertions: 1, failures: 0, errors: 0, skips: 1, status: "⚠️ Partial" } ],
    })
    assert_includes partial["Unit Tests"], "⚠️ Partial"

    original_argv = ARGV.dup
    original_program = $0
    original_new = TestStatisticsUpdater.method(:new)
    cli_updater = Object.new
    cli_updater.define_singleton_method(:update_all) { true }
    TestStatisticsUpdater.define_singleton_method(:new) { |_options| cli_updater }
    begin
      ARGV.replace([ "all" ])
      main
      entrypoint = "#{File.expand_path('../../lib/test_statistics_updater.rb', __dir__)}:entrypoint"
      $0 = entrypoint
      eval("if __FILE__ == $0\n  main\nend", TOPLEVEL_BINDING, entrypoint, 895)
    ensure
      ARGV.replace(original_argv)
      $0 = original_program
      TestStatisticsUpdater.define_singleton_method(:new, original_new)
    end
  end

  private

  def with_singleton(object, name, replacement)
    original = object.method(name)
    object.define_singleton_method(name) do |*args, **kwargs|
      replacement.respond_to?(:call) ? replacement.call(*args, **kwargs) : replacement
    end
    yield
  ensure
    object.define_singleton_method(name, original)
  end
end
