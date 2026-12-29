require "test_helper"

class UserLocaleTest < ActiveSupport::TestCase
  setup { @user = users(:two) }

  test "locale may be blank, meaning follow the browser" do
    @user.locale = ""
    assert @user.valid?
    assert_nil @user.locale
  end

  test "every available locale is accepted" do
    I18n.available_locales.each do |code|
      @user.locale = code.to_s
      assert @user.valid?, "#{code} should be valid"
    end
  end

  test "an unsupported locale is rejected" do
    @user.locale = "xx"
    assert_not @user.valid?
    assert_includes @user.errors.attribute_names, :locale
  end
end
