# frozen_string_literal: true

require "test_helper"
require "rake"

class VersionTaskTest < ActiveSupport::TestCase
  setup do
    Rails.application.load_tasks unless Rake::Task.task_defined?("version:bump")
    @steps = []
  end

  test "raising the version regenerates the docs afterwards" do
    steps = @steps
    bump { |part| steps << "bumped #{part}" && "1.2.3" }

    assert_equal [ "bumped patch", "docs" ], @steps
  end

  test "the docs are left alone when the version is refused" do
    assert_raises(SystemExit) { bump { raise ArgumentError, "Use patch, minor or major" } }

    assert_empty @steps
  end

  private

  def bump(&block)
    version = Object.new
    version.define_singleton_method(:bump, &block)
    docs = Object.new
    steps = @steps
    docs.define_singleton_method(:update_all_readmes) { steps << "docs" }

    capture_io do
      swap_method(AppVersion, :new, ->(*) { version }) do
        swap_method(ReadmeTemplateRenderer, :new, ->(*) { docs }) do
          Rake::Task["version:bump"].reenable
          Rake::Task["version:bump"].invoke("patch")
        end
      end
    end
  end
end
