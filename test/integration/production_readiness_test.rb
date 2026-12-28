# frozen_string_literal: true

require "test_helper"

class ProductionReadinessTest < ActiveSupport::TestCase
  # Stands in for Puma's configuration DSL and records the plugins it loads.
  class PumaRecorder
    attr_reader :plugins

    def initialize
      @plugins = []
    end

    def plugin(name) = @plugins << name
    def method_missing(*) = nil
    def respond_to_missing?(*) = true
  end

  test "every file eager loads, as it must for production to boot" do
    assert_nothing_raised { Rails.application.eager_load! }
  end

  test "Puma runs Solid Queue in production by default" do
    assert_includes puma_plugins("RAILS_ENV" => "production"), :solid_queue
  end

  test "Puma leaves jobs to a separate process when told to" do
    plugins = puma_plugins("RAILS_ENV" => "production", "SOLID_QUEUE_IN_PUMA" => "false")

    assert_not_includes plugins, :solid_queue
  end

  test "Puma does not run Solid Queue in development by default" do
    assert_not_includes puma_plugins("RAILS_ENV" => "development"), :solid_queue
  end

  private

  def puma_plugins(env)
    original = ENV.to_h
    ENV.delete("SOLID_QUEUE_IN_PUMA")
    ENV.update(env)
    recorder = PumaRecorder.new
    recorder.instance_eval(Rails.root.join("config/puma.rb").read)
    recorder.plugins
  ensure
    ENV.replace(original)
  end
end
