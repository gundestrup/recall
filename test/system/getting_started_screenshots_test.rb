require "application_system_test_case"

# Generates the localized screenshots used on app/views/info/getting_started.html.erb and learning.html.erb.
# Regenerate after UI changes or when a locale is added:
#   bin/generate-getting-started-screenshots
# Captures every locale in I18n.available_locales, writes PNGs to
# tmp/getting_started_screenshots/<locale>/ and AVIFs to
# app/assets/images/getting_started/<locale>/ (requires `magick` on PATH).
class GettingStartedScreenshotsTest < ApplicationSystemTestCase
  include UiTestHelper

  SHOT_DIR = Rails.root.join("tmp", "getting_started_screenshots")
  IMG_DIR = Rails.root.join("app", "assets", "images", "getting_started")

  DEMO = {
    en: { pile: "First Aid", head: "Unresponsive person",
          front: "What are the first three steps when you find an unresponsive person?",
          back: "Check response, call 911, start chest compressions (30:2).",
          note: "American Heart Association",
          progress: { "Bones of the hand" => "Scaphoid", "Heart sounds" => "Mitral stenosis", "Antibiotics" => "Gentamicin" } },
    da: { pile: "Førstehjælp", head: "Bevidstløs person",
          front: "Hvad er de tre første skridt, når du finder en bevidstløs person?",
          back: "Tjek respons, kald 112, start hjertemassage (30:2).",
          note: "Dansk Råd for Genoplivning",
          progress: { "Håndens knogler" => "Bådbenet", "Hjertelyde" => "Mitralstenose", "Antibiotika" => "Gentamicin" } },
  }.freeze

  def setup
    FileUtils.mkdir_p(SHOT_DIR)
    @category = categories(:one)
    @pile = piles(:four)
    page.current_window.resize_to(1280, 900)
  end

  test "capture getting started screenshots for all locales" do
    I18n.available_locales.each do |locale|
      demo = DEMO[locale] || DEMO[:en]
      learn_pile = @category.piles.create!(name: demo[:pile], user: users(:two), published: true)
      learn_pile.cards.create!(head: demo[:head], front: demo[:front], back: demo[:back],
        note: demo[:note], published: true)

      visit search_index_path(locale: locale)
      assert_selector "h1"
      shot(locale, "learn_search")

      visit category_pile_path(@category, @pile, locale: locale)
      assert_text @pile.name
      shot(locale, "learn_pile")

      visit learn_category_pile_path(@category, learn_pile, locale: locale)
      assert_text learn_pile.name
      shot(locale, "learn_start")

      find("button[data-action='card-reveal#show']").click
      shot(locale, "learn_reveal")

      visit new_user_session_path(locale: locale)
      shot(locale, "create_sign_in")

      visit category_path(@category, locale: locale)
      assert_text @category.name
      shot(locale, "create_category")
    end

    ui_sign_in(users(:two))

    I18n.available_locales.each do |locale|
      visit new_category_pile_card_path(@category, @pile, locale: locale)
      shot(locale, "create_card")

      visit category_pile_path(@category, @pile, locale: locale)
      assert_text @pile.name
      shot(locale, "create_import")

      demo = DEMO[locale] || DEMO[:en]
      capture_rating_colors(locale, @category.piles.find_by!(name: demo[:pile]))
      capture_progress_colors(locale, demo[:progress])
    end

    convert_to_avif
  end

  private

  # The four rating buttons, on a card that was last reviewed six days ago.
  def capture_rating_colors(locale, pile)
    learn(pile.cards.first, stability: 6, days_ago: 6)
    visit learn_category_pile_path(@category, pile, locale: locale)
    find("button[data-action='card-reveal#show']").click
    assert_selector "button[name=rating]", count: 4
    shot(locale, "learning_ratings", element: find("[data-controller~='card-reveal']"))
  end

  # One pile for each color of the progress bar: green, yellow and red.
  def capture_progress_colors(locale, piles)
    UserLearning.where(user: users(:two)).delete_all
    # Per pile: stability and days since the last review of its first card, and whether its second card is forgotten.
    [ [ 40, 10, false ], [ 6, 40, false ], [ 6, 12, true ] ].zip(piles) do |(stability, days_ago, forgotten), (name, head)|
      pile = @category.piles.create!(name: name, user: users(:two), published: true)
      cards = [ head, "#{head} 2" ].map { |title| pile.cards.create!(head: title, front: "?", back: "!", published: true) }
      learn(cards.first, stability: stability, days_ago: days_ago)
      learn(cards.last, stability: 1, days_ago: 1, rating: 1, incorrect_count: 3) if forgotten
    end

    # An element screenshot stops at the edge of the window, so make room for the whole section.
    page.current_window.resize_to(1280, 1500)
    visit user_path(users(:two), locale: locale)
    assert_selector "#learning progress", count: 3
    %w[is-success is-warning is-danger].each { |color| assert_selector "#learning progress.#{color}", count: 1 }
    shot(locale, "learning_progress", element: find("#learning"))
    page.current_window.resize_to(1280, 900)
  end

  def learn(card, stability:, days_ago:, **attributes)
    UserLearning.create!({ user: users(:two), card: card, state: :review, rating: 3, stability: stability, difficulty: 5, times_studied: 3,
                           last_learned_at: days_ago.days.ago, next_review_at: (stability - days_ago).days.from_now }.merge(attributes))
  end

  def shot(locale, name, element: nil)
    sleep 0.5
    dir = SHOT_DIR.join(locale.to_s)
    FileUtils.mkdir_p(dir)
    path = dir.join("#{name}.png")
    element ? element.native.save_screenshot(path.to_s) : page.save_screenshot(path)
    assert File.exist?(path), "expected screenshot #{path} to exist"
  end

  def convert_to_avif
    Dir.glob(SHOT_DIR.join("*", "*.png")).each do |png|
      locale = File.basename(File.dirname(png))
      out_dir = IMG_DIR.join(locale)
      FileUtils.mkdir_p(out_dir)
      out = out_dir.join("#{File.basename(png, '.png')}.avif")
      assert system("magick", png.to_s, "-quality", "55", out.to_s), "magick failed for #{png}"
      assert_equal "ftypavif", File.binread(out, 8, 4), "#{out} is not an AVIF file"
    end
  end
end
