require "test_helper"

class LocaleFlagHelperTest < ActionView::TestCase
  tests ApplicationHelper

  test "every available locale has a flag image that exists" do
    I18n.available_locales.each do |locale|
      html = locale_flag(locale)
      assert html.present?, "no flag configured for #{locale}"
      assert_includes html, "language-flag"
      assert_includes html, 'aria-hidden="true"'
      assert_includes html, 'alt=""'
    end
  end

  test "a locale without a flag shows nothing" do
    assert_nil locale_flag(:xx)
  end
end
