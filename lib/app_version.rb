# frozen_string_literal: true

# The number in VERSION and its heading in CHANGELOG.md, for bin/rails version:bump.
class AppVersion
  PARTS = %w[major minor patch].freeze

  def initialize(root = Rails.root)
    @file = Pathname(root).join("VERSION")
    @changelog = Pathname(root).join("CHANGELOG.md")
  end

  def to_s = @file.read.chomp

  # Raises the number and gives the lines under Unreleased its heading. Changes nothing
  # when it raises an ArgumentError.
  def bump(part, date: Date.current)
    raise ArgumentError, "Use patch, minor or major" unless PARTS.include?(part)

    current = to_s
    following = number_after(current, PARTS.index(part))
    text = release_notes(current, following, date)
    @file.write("#{following}\n")
    @changelog.write(text)
    following
  end

  private

  def number_after(version, index)
    numbers = Gem::Version.new(version).segments
    numbers.each_index.map { it < index ? numbers[it] : (it == index ? numbers[it] + 1 : 0) }.join(".")
  end

  def release_notes(current, following, date)
    text = @changelog.read
    unreleased = text[/^## \[Unreleased\]\n(.*?)^## \[/m, 1]
    raise ArgumentError, "CHANGELOG.md has nothing under Unreleased" if unreleased.blank?

    # Before the first release the link shows all commits of the branch.
    links = %r{^\[Unreleased\]: (.+)/(?:compare/v#{Regexp.escape(current)}\.\.\.|commits/)(\S+)$}
    raise ArgumentError, "CHANGELOG.md has no Unreleased link from v#{current}" unless text.match?(links)

    text.sub("## [Unreleased]\n", "## [Unreleased]\n\n## [#{following}] - #{date.iso8601}\n")
      .sub(links) { "[Unreleased]: #{$1}/compare/v#{following}...#{$2}\n[#{following}]: #{$1}/releases/tag/v#{following}" }
  end
end
