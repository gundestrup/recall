require "test_helper"

class FlashHelperTest < ActionView::TestCase
  test "flash_timeout keeps errors and warnings on screen longer" do
    expected = { alert: 10000, error: 10000, notice: 5000, warning: 7000, unknown: 5000 }

    expected.each do |type, timeout|
      assert_equal timeout, flash_timeout(type)
      assert_equal timeout, flash_timeout(type.to_s)
    end
  end
end
