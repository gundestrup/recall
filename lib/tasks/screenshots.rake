# frozen_string_literal: true

namespace :screenshots do
  desc "Regenerate localized getting-started screenshots (all I18n.available_locales)"
  task getting_started: :environment do
    # Captures each locale via headless Chrome and converts to AVIF (needs `magick` on PATH).
    # Output: app/assets/images/getting_started/<locale>/*.avif
    sh "bundle exec ruby -Itest test/system/getting_started_screenshots_test.rb"
  end
end
