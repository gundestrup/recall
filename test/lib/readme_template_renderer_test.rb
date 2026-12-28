# frozen_string_literal: true

require "test_helper"
require "tmpdir"
require "yaml"
require "fileutils"
require_relative "../../lib/readme_template_renderer"

class ReadmeTemplateRendererTest < ActiveSupport::TestCase
  def self.summary_data
    types = %w[unit system controller integration mailer channel service]
    types.to_h { |type| [ type, { "files" => 1, "tests" => 2, "assertions" => 3, "success_rate" => 100.0 } ] }.merge(
      "total" => { "files" => 7, "tests" => 14, "assertions" => 21, "success_rate" => 100.0 }
    )
  end

  DATA = {
    "status" => "✅ Ready", "status_message" => "all good", "test_runs" => 10,
    "test_assertions" => 20, "failures" => 0, "errors" => 0, "skips" => 0,
    "success_rate" => 100.0, "ruby_version" => "3.4", "rails_version" => "8.1",
    "database" => "SQLite 3 (FTS5)", "current_time" => "now", "home_url" => "/",
    "docs_url" => "/docs", "dev_url" => "/dev", "security_url" => "/security",
    "contributing_url" => "/contributing", "unit_tests" => {}, "system_tests" => {},
    "controller_tests" => {}, "integration_tests" => {}, "mailer_tests" => {},
    "channel_tests" => {}, "service_tests" => {}, "test_summary" => summary_data
  }.freeze

  def setup
    @renderer = ReadmeTemplateRenderer.new
  end

  test "loads existing and missing template update data" do
    Dir.mktmpdir do |dir|
      existing = File.join(dir, "updates.yml")
      File.write(existing, { "README" => "yesterday" }.to_yaml)
      renderer = renderer_with_data_dir(dir, existing)
      assert_equal({ "README" => "yesterday" }, renderer.instance_variable_get(:@template_updates))

      missing = renderer_with_data_dir(dir, File.join(dir, "missing.yml"))
      assert_equal({}, missing.instance_variable_get(:@template_updates))
    end
  end

  test "renders contexts and shared sections with default and named timestamps" do
    renderer = renderer_with_data(DATA)
    context = renderer.create_template_context(DATA)
    assert_equal "now", context.template_updated_at
    assert_equal "recall", context.application_name
    assert_includes context.render_status_section, "Latest Test Run"
    assert_includes context.render_status_section, "10 runs"
    assert_includes context.render_footer_section, "/docs"
    assert_includes context.render_test_table_section, "Latest Full-Suite Result"
    table_row = "| now | `bundle exec rails test` (parallel by default) | 10 |"
    assert_includes context.render_test_table_section, table_row
    assert_equal Date.current.strftime("%B %d, %Y"), context.current_date

    renderer.instance_variable_get(:@template_updates)["README"] = "recorded"
    named = renderer.create_template_context(DATA, "README")
    assert_equal "recorded", named.template_updated_at
    assert_includes renderer.render_status_section("README"), "Run date**: now"
    assert_includes renderer.render_footer_section("README"), "Template content updated**: recorded"
    assert_includes renderer.render_test_table_section("README"), table_row
  end

  test "gem versions come from Gemfile.lock" do
    assert_equal Rails.version, @renderer.gem_version("rails")
    assert_equal Gem.loaded_specs.fetch("puma").version.to_s, @renderer.create_template_context(DATA).gem_version("puma")
    assert_raises(ArgumentError) { @renderer.gem_version("no-such-gem") }
  end

  test "the templates name real gems and have no gem version typed in" do
    names = Rails.root.glob("docs/templates/*.erb").flat_map { |path| path.read.scan(/<%= gem_version\("([^"]+)"\) %>/).flatten }

    assert_operator names.size, :>, 40
    names.each { |name| assert_match(/\A\d/, @renderer.gem_version(name)) }
    assert_no_match(/^- \*\*\[.+\*\* \d/, Rails.root.join("docs/templates/README.gems.md.erb").read)
  end

  test "loads complete data and fills missing defaults" do
    renderer = renderer_with_data_dir("/tmp", "/tmp/no-such-template-updates.yml")
    Dir.mktmpdir do |dir|
      path = File.join(dir, "test_data_current.yml")
      renderer.instance_variable_set(:@data_dir, dir)
      File.write(path, DATA.slice("status", "unit_tests").to_yaml)
      data = renderer.send(:load_test_data)
      assert_equal({}, data["system_tests"])
      assert_equal 0, data["test_summary"]["total"]["tests"]

      complete = DATA.merge("test_summary" => DATA["test_summary"])
      File.write(path, complete.to_yaml)
      loaded = renderer.send(:load_test_data)
      assert_equal DATA["test_summary"], loaded["test_summary"]
    end
  end

  test "returns default data when test data file is absent" do
    Dir.mktmpdir do |dir|
      renderer = renderer_with_data_dir(dir, File.join(dir, "updates.yml"))
      data = renderer.send(:load_test_data)
      assert_equal 0, data.dig("test_statistics", "runs")
      assert_equal "Unknown", data.dig("project_info", "ruby_version")
    end
  end

  test "records, saves, and retrieves template update timestamps" do
    Dir.mktmpdir do |dir|
      renderer = renderer_with_data_dir(dir, File.join(dir, "nested", "updates.yml"))
      renderer.send(:record_template_update, "README")
      assert File.exist?(File.join(dir, "nested", "updates.yml"))
      assert_equal renderer.send(:get_template_update_time, "README"), renderer.instance_variable_get(:@template_updates)["README"]
      assert_equal renderer.instance_variable_get(:@current_time), renderer.send(:get_template_update_time, "missing")
    end
  end

  test "generates templates for each output location and handles missing and errors" do
    Dir.mktmpdir do |dir|
      renderer = renderer_with_data(DATA)
      renderer.instance_variable_set(:@data_dir, dir)
      renderer.instance_variable_set(:@template_updates_file, File.join(dir, "updates.yml"))
      templates = File.join(dir, "templates")
      renderer.instance_variable_set(:@templates_dir, templates)
      FileUtils.mkdir_p(templates)
      File.write(File.join(templates, "README.md.erb"), "main <%= status %>")
      File.write(File.join(templates, "README.development.md.erb"), "dev")
      File.write(File.join(templates, "index.md.erb"), "index")
      File.write(File.join(templates, "README.gems.md.erb"), "gems")
      File.write(File.join(templates, "other.md.erb"), "other")

      generated = {}
      with_singleton(File, :write, lambda { |path, content|
        if path.start_with?(File.expand_path(File.join(__dir__, "../.."))) && path.end_with?(".md")
          generated[path] = content
        else
          File.open(path, "w") { |file| file.write(content) }
        end
      }) do
        renderer.generate_readme_from_template("README")
        renderer.generate_readme_from_template("README.development")
        renderer.generate_readme_from_template("index")
        renderer.generate_readme_from_template("README.gems")
        renderer.generate_readme_from_template("other")
        renderer.generate_readme_from_template("missing")
        assert_equal "main ✅ Ready", generated.find { |path, _| path.end_with?("/README.md") }&.last
        assert_equal "index", generated.find { |path, _| path.end_with?("/docs/README.md") }&.last
        assert_equal "gems", generated.find { |path, _| path.end_with?("/docs/gems.md") }&.last
        assert_equal "other", generated.find { |path, _| path.end_with?("/docs/other.md") }&.last

        File.write(File.join(templates, "broken.md.erb"), "<%= missing_method %>")
        renderer.define_singleton_method(:load_test_data) { raise "broken data" }
        renderer.generate_readme_from_template("broken")
      end
    end
  end

  test "regenerates unique templates while excluding partials and README variants" do
    renderer = @renderer
    calls = []
    renderer.define_singleton_method(:generate_readme_from_template) { |name| calls << name }
    with_singleton(Dir, :glob, lambda { |pattern|
      case pattern
      when /README\*\.erb/ then [ "README.md.erb", "README.md.erb" ]
      else [ "_partial.md.erb", "README.other.md.erb", "guide.md.erb", "guide.md.erb" ]
      end
    }) do
      with_singleton(File, :exist?, ->(path) { path.end_with?("index.md.erb") }) do
        renderer.regenerate_all_readmes
      end
    end
    assert_equal [ "README", "index", "guide" ], calls

    with_singleton(Dir, :glob, ->(_pattern) { [] }) do
      with_singleton(File, :exist?, ->(_path) { false }) { renderer.regenerate_all_readmes }
    end
  end

  test "delegates update_all_readmes to regeneration" do
    called = false
    @renderer.define_singleton_method(:regenerate_all_readmes) { called = true }
    @renderer.update_all_readmes
    assert called
  end

  test "renders hashes with supplied local variables" do
    assert_raises(NoMethodError) { { name: "Recall" }.result_with_hash(name: "Recall") }
    assert_raises(NoMethodError) { {}.result_with_hash({}) }
  end

  def renderer_with_data(data)
    renderer = ReadmeTemplateRenderer.new
    renderer.define_singleton_method(:load_test_data) { data }
    renderer
  end

  def renderer_with_data_dir(data_dir, updates_file)
    renderer = ReadmeTemplateRenderer.new
    renderer.instance_variable_set(:@data_dir, data_dir)
    renderer.instance_variable_set(:@template_updates_file, updates_file)
    renderer.send(:load_template_updates)
    renderer
  end

  def with_singleton(object, name, replacement)
    original = object.method(name)
    object.define_singleton_method(name, &replacement)
    yield
  ensure
    object.define_singleton_method(name, original)
  end
end
