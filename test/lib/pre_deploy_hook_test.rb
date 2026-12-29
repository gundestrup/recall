# frozen_string_literal: true

require "test_helper"
require "open3"

# Runs the hook with a stand-in for Kamal that notes what it is asked to do.
class PreDeployHookTest < ActiveSupport::TestCase
  HOOK = Rails.root.join(".kamal/hooks/pre-deploy").to_s

  test "the backup uses the image and the volume from the Kamal configuration" do
    output, status = run_hook(<<~YAML)
      :repository: localhost:5555/clinic
      :volume_args:
      - "--volume"
      - clinic_storage:/rails/storage
    YAML

    assert_predicate status, :success?, output
    assert_includes output, "--volume clinic_storage:/rails/storage localhost:5555/clinic:abc123 bin/backup-database"
  end

  test "without a volume in the configuration the deploy stops" do
    output, status = run_hook(":repository: localhost:5555/clinic\n")

    assert_not status.success?
    assert_not_includes output, "docker run"
  end

  private

  def run_hook(config)
    Dir.mktmpdir do |directory|
      FileUtils.mkdir_p("#{directory}/bin")
      File.write("#{directory}/config.yml", config)
      File.write("#{directory}/bin/kamal", "#!/bin/sh\nif [ \"$1\" = config ]; then cat config.yml; else echo \"$@\"; fi\n")
      File.chmod(0o755, "#{directory}/bin/kamal")
      Open3.capture2e({ "KAMAL_VERSION" => "abc123", "KAMAL_DESTINATION" => nil }, "sh", HOOK, chdir: directory)
    end
  end
end
