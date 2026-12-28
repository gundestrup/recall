#!/usr/bin/env ruby

# README Template Renderer
# Renders ERB templates with test data and project information

require "erb"
require "yaml"
require "ostruct"
require "fileutils"
require "bundler"

class ReadmeTemplateRenderer
  PROJECT_ROOT = File.expand_path("..", __dir__)

  OUTPUT_FILENAMES = {
    "README.scripts_tasks" => "scripts-and-tasks.md",
    "README.solid_queue" => "solid-queue.md",
    "README.stack_database" => "database.md",
  }.freeze

  def initialize
    @templates_dir = File.join(File.dirname(__FILE__), "..", "docs", "templates")
    @data_dir = File.join(File.dirname(__FILE__), "..", "docs", "data")
    @current_time = Time.now.utc.strftime("%B %d, %Y at %I:%M %p UTC")
    @template_updates_file = File.join(@data_dir, "template_updates.yml")
    load_template_updates
  end

  def regenerate_all_readmes
    puts "🔄 Regenerating all README files from templates..."

    # Find all README templates and index template
    template_files = Dir.glob(File.join(@templates_dir, "README*.erb"))
    index_template = File.join(@templates_dir, "index.md.erb")
    template_files << index_template if File.exist?(index_template)

    # Add all other .md.erb templates (excluding partials and README.*)
    other_templates = Dir.glob(File.join(@templates_dir, "*.md.erb"))
    # Exclude partials (files with underscores), README files (already handled), and shared directory
    other_templates.reject! { |f| File.basename(f).include?("_") || File.basename(f).start_with?("README.") }
    template_files.concat(other_templates)

    # Remove duplicates
    template_files = template_files.uniq

    template_files.each do |template_path|
      filename = File.basename(template_path, ".md.erb")
      generate_readme_from_template(filename)
    end

    puts "✅ Regenerated #{template_files.length} README files from templates"
  end

  def generate_readme_from_template(filename)
    template_path = File.join(@templates_dir, "#{filename}.md.erb")

    # Determine output path based on file type
    if filename == "README" || filename == "README.development"
      # Keep main README and development README in root
      output_path = File.join(File.dirname(__FILE__), "..", "#{filename}.md")
    elsif filename == "index"
      # Index file goes to docs/ directory as README.md
      output_path = File.join(File.dirname(__FILE__), "..", "docs", "README.md")
    else
      # All other templates go to docs/ directory
      docs_filename = OUTPUT_FILENAMES.fetch(filename) do
        name = filename.start_with?("README.") ? filename.sub(/^README\./, "") : filename
        "#{name.downcase}.md"
      end
      output_path = File.join(File.dirname(__FILE__), "..", "docs", docs_filename)
    end

    unless File.exist?(template_path)
      puts "  ⚠️  Template not found: #{template_path}"
      return
    end

    begin
      data = load_test_data
      template = ERB.new(File.read(template_path))

      # Record template update time
      record_template_update(filename)

      # Create a context with all data accessible including partial methods
      context = create_template_context(data, filename)

      generated_content = template.result(context.instance_eval { binding })

      File.write(output_path, generated_content.sub(/\n{2,}\z/, "\n"))
      puts "  ✅ Generated #{filename}"
    rescue => e
      puts "  ❌ Error generating #{filename}: #{e.message}"
    end
  end

  def create_template_context(data, filename = nil)
    # Create a context that includes both data and helper methods
    renderer = self  # Capture the renderer instance

    context = OpenStruct.new(
      # Test data
      "status" => data["status"],
      "status_message" => data["status_message"],
      "test_runs" => data["test_runs"],
      "test_assertions" => data["test_assertions"],
      "failures" => data["failures"],
      "errors" => data["errors"],
      "skips" => data["skips"],
      "success_rate" => data["success_rate"],
      "ruby_version" => ruby_version,
      "rails_version" => gem_version("rails"),
      "database" => data["database"],
      "current_time" => data["current_time"],
      "home_url" => data["home_url"],
      "docs_url" => data["docs_url"],
      "dev_url" => data["dev_url"],
      "security_url" => data["security_url"],
      "contributing_url" => data["contributing_url"],
      # Test summary data
      "unit_tests" => data["unit_tests"],
      "system_tests" => data["system_tests"],
      "controller_tests" => data["controller_tests"],
      "integration_tests" => data["integration_tests"],
      "mailer_tests" => data["mailer_tests"],
      "channel_tests" => data["channel_tests"],
      "service_tests" => data["service_tests"],
      "test_summary" => data["test_summary"],
      # Application configuration
      "application_name" => "recall",
      # Template-specific update time
      "template_updated_at" => filename ? get_template_update_time(filename) : data["current_time"]
    )

    # Add helper methods to the context
    context.define_singleton_method(:render_status_section) do
      renderer.render_status_section(filename)
    end

    context.define_singleton_method(:render_footer_section) do
      renderer.render_footer_section(filename)
    end

    context.define_singleton_method(:render_test_table_section) do
      renderer.render_test_table_section(filename)
    end

    context.define_singleton_method(:gem_version) { |name| renderer.gem_version(name) }

    context.define_singleton_method(:current_date) do
      Date.current.strftime("%B %d, %Y")
    end

    context
  end

  # The version in Gemfile.lock, so that no document has to repeat it by hand.
  def gem_version(name)
    @gem_versions ||= Bundler::LockfileParser.new(File.read(File.join(PROJECT_ROOT, "Gemfile.lock")))
      .specs.to_h { |spec| [ spec.name, spec.version.to_s ] }
    @gem_versions.fetch(name) { raise ArgumentError, "#{name} is not in Gemfile.lock" }
  end

  def ruby_version
    File.read(File.join(PROJECT_ROOT, ".ruby-version")).strip
  end

  def render_status_section(filename = nil)
    template_path = File.join(@templates_dir, "shared", "_status_section.md.erb")
    data = load_test_data

    template = ERB.new(File.read(template_path))
    # Create a simple binding context with direct variable access
    context = OpenStruct.new(
      "status" => data["status"],
      "status_message" => data["status_message"],
      "test_runs" => data["test_runs"],
      "test_assertions" => data["test_assertions"],
      "failures" => data["failures"],
      "errors" => data["errors"],
      "skips" => data["skips"],
      "success_rate" => data["success_rate"],
      "ruby_version" => data["ruby_version"],
      "rails_version" => data["rails_version"],
      "database" => data["database"],
      "current_time" => data["current_time"],
      "template_updated_at" => filename ? get_template_update_time(filename) : data["current_time"]
    )
    template.result(context.instance_eval { binding })
  end

  def render_footer_section(filename = nil)
    template_path = File.join(@templates_dir, "shared", "_footer_section.md.erb")
    data = load_test_data

    template = ERB.new(File.read(template_path))
    # Create a simple binding context with direct variable access
    context = OpenStruct.new(
      "home_url" => data["home_url"],
      "docs_url" => data["docs_url"],
      "dev_url" => data["dev_url"],
      "security_url" => data["security_url"],
      "contributing_url" => data["contributing_url"],
      "current_time" => data["current_time"],
      "template_updated_at" => filename ? get_template_update_time(filename) : data["current_time"]
    )
    template.result(context.instance_eval { binding })
  end

  def render_test_table_section(filename = nil)
    template_path = File.join(@templates_dir, "shared", "_test_table_section.md.erb")
    data = load_test_data

    template = ERB.new(File.read(template_path))

    # Create a context with all test data accessible
    context = OpenStruct.new(
      "current_time" => data["current_time"],
      "template_updated_at" => filename ? get_template_update_time(filename) : data["current_time"],
      "test_runs" => data["test_runs"],
      "test_assertions" => data["test_assertions"],
      "failures" => data["failures"],
      "errors" => data["errors"],
      "skips" => data["skips"],
      "unit_tests" => data["unit_tests"],
      "system_tests" => data["system_tests"],
      "controller_tests" => data["controller_tests"],
      "integration_tests" => data["integration_tests"],
      "mailer_tests" => data["mailer_tests"],
      "channel_tests" => data["channel_tests"],
      "service_tests" => data["service_tests"],
      "test_summary" => data["test_summary"]
    )
    template.result(context.instance_eval { binding })
  end

  def update_all_readmes
    puts "🔄 Updating all README files with current test data..."

    # Use the new template-based regeneration approach
    regenerate_all_readmes
  end

  private

  def load_template_updates
    if File.exist?(@template_updates_file)
      @template_updates = YAML.load_file(@template_updates_file) || {}
    else
      @template_updates = {}
    end
  end

  def record_template_update(filename)
    @template_updates[filename] = Time.now.utc.strftime("%B %d, %Y at %I:%M %p UTC")
    save_template_updates
  end

  def get_template_update_time(filename)
    @template_updates[filename] || @current_time
  end

  def save_template_updates
    FileUtils.mkdir_p(File.dirname(@template_updates_file))
    File.write(@template_updates_file, @template_updates.to_yaml)
  end

  def load_test_data
    data_file = File.join(@data_dir, "test_data_current.yml")

    if File.exist?(data_file)
      data = YAML.load_file(data_file)
      # Ensure we have default values for all test types
      data["unit_tests"] ||= {}
      data["system_tests"] ||= {}
      data["controller_tests"] ||= {}
      data["integration_tests"] ||= {}
      data["mailer_tests"] ||= {}
      data["channel_tests"] ||= {}
      data["service_tests"] ||= {}
      data["test_summary"] ||= {
        "unit" => { "files" => 0, "tests" => 0, "assertions" => 0, "success_rate" => 0.0 },
        "system" => { "files" => 0, "tests" => 0, "assertions" => 0, "success_rate" => 0.0 },
        "controller" => { "files" => 0, "tests" => 0, "assertions" => 0, "success_rate" => 0.0 },
        "integration" => { "files" => 0, "tests" => 0, "assertions" => 0, "success_rate" => 0.0 },
        "mailer" => { "files" => 0, "tests" => 0, "assertions" => 0, "success_rate" => 0.0 },
        "channel" => { "files" => 0, "tests" => 0, "assertions" => 0, "success_rate" => 0.0 },
        "service" => { "files" => 0, "tests" => 0, "assertions" => 0, "success_rate" => 0.0 },
        "total" => { "files" => 0, "tests" => 0, "assertions" => 0, "success_rate" => 0.0 },
      }
      data
    else
      puts "⚠️  Test data file not found: #{data_file}"
      default_test_data
    end
  end

  def default_test_data
    {
      "test_statistics" => {
        "runs" => 0,
        "assertions" => 0,
        "failures" => 0,
        "errors" => 0,
        "skips" => 0,
        "success_rate" => 0.0,
        "status" => "⚠️ Unknown",
        "status_message" => "Test data not available",
      },
      "project_info" => {
        "ruby_version" => "Unknown",
        "rails_version" => "Unknown",
        "database" => "Unknown",
        "home_url" => "/",
        "docs_url" => "/README.md",
        "dev_url" => "/README.development.md",
        "security_url" => "/SECURITY.md",
        "contributing_url" => "/CONTRIBUTING.md",
      },
    }
  end
end

# Helper method to extend Hash for ERB template rendering
class Hash
  def result_with_hash(hash)
    binding = binding
    hash.each { |key, value| binding.local_variable_set(key, value) }

    ERB.new(self).result(binding)
  end
end
