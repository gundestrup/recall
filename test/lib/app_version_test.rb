# frozen_string_literal: true

require "test_helper"
require "tmpdir"

class AppVersionTest < ActiveSupport::TestCase
  URL = "https://github.com/gundestrup/recall"

  setup do
    @root = Pathname(Dir.mktmpdir)
    write "- A new button."
  end

  teardown { @root.rmtree }

  test "VERSION is the newest release in the changelog" do
    version = AppVersion.new.to_s
    changelog = Rails.root.join("CHANGELOG.md").read

    assert_match(/\A\d+\.\d+\.\d+\z/, version)
    newest = changelog[/^## \[(\d[^\]]*)\] - \d{4}-\d\d-\d\d$/, 1]
    assert_equal version, newest || "0.0.0" # nothing released yet
    assert_includes changelog, "[#{newest}]: #{URL}/releases/tag/v#{newest}\n" if newest
  end

  test "raises the patch, minor or major number" do
    { "patch" => "1.9.4", "minor" => "1.10.0", "major" => "2.0.0" }.each do |part, version|
      write "- A new button."

      assert_equal version, bump(part)
      assert_equal "#{version}\n", @root.join("VERSION").read
    end
  end

  test "moves the unreleased changes to a dated heading" do
    bump "patch"

    assert_equal <<~MARKDOWN, @root.join("CHANGELOG.md").read
      # Changelog

      ## [Unreleased]

      ## [1.9.4] - 2027-01-02

      - A new button.

      ## [1.9.3] - 2026-12-31

      - Old.

      [Unreleased]: #{URL}/compare/v1.9.4...master
      [1.9.4]: #{URL}/releases/tag/v1.9.4
      [1.9.3]: #{URL}/releases/tag/v1.9.3
    MARKDOWN
  end

  test "makes the first release" do
    @root.join("VERSION").write("0.0.0\n")
    @root.join("CHANGELOG.md").write("## [Unreleased]\n\n- All.\n\n## [Previous Releases]\n\n- Old.\n\n[Unreleased]: #{URL}/commits/master\n")

    assert_equal "1.0.0", bump("major")
    assert_equal <<~MARKDOWN, @root.join("CHANGELOG.md").read
      ## [Unreleased]

      ## [1.0.0] - 2027-01-02

      - All.

      ## [Previous Releases]

      - Old.

      [Unreleased]: #{URL}/compare/v1.0.0...master
      [1.0.0]: #{URL}/releases/tag/v1.0.0
    MARKDOWN
  end

  test "changes nothing for an unknown part or without changes to release" do
    assert_refused("Use patch, minor or major") { bump "large" }
    assert_refused("Use patch, minor or major") { bump nil }

    write ""
    assert_refused("CHANGELOG.md has nothing under Unreleased") { bump "patch" }
  end

  private

  def bump(part) = AppVersion.new(@root).bump(part, date: Date.new(2027, 1, 2))

  def assert_refused(message, &)
    assert_no_changes -> { @root.children.sort.map(&:read) } do
      assert_equal message, assert_raises(ArgumentError, &).message
    end
  end

  def write(unreleased)
    @root.join("VERSION").write("1.9.3\n")
    @root.join("CHANGELOG.md").write([ "# Changelog", "## [Unreleased]", unreleased.presence,
      "## [1.9.3] - 2026-12-31", "- Old.",
      "[Unreleased]: #{URL}/compare/v1.9.3...master\n[1.9.3]: #{URL}/releases/tag/v1.9.3\n" ].compact.join("\n\n"))
  end
end
