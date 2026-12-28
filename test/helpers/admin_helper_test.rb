require "test_helper"

class AdminHelperTest < ActionView::TestCase
  include AdminHelper

  test "get_log_line_class classifies error lines" do
    assert_equal "error", get_log_line_class("fatal exception occurred")
  end

  test "get_log_line_class classifies warning, info, success, and plain lines" do
    assert_equal "warning", get_log_line_class("WARNING: retrying")
    assert_equal "info", get_log_line_class("Started request")
    assert_equal "success", get_log_line_class("successfully done")
    assert_equal "", get_log_line_class("plain message")
  end

  test "get_log_line_class gives earlier classifications precedence" do
    assert_equal "error", get_log_line_class("fatal error completed successfully")
    assert_equal "success", get_log_line_class("completed successfully")
  end

  test "get_log_line_class does not treat a count of zero as a problem" do
    assert_equal "info", get_log_line_class("Completed 200 OK, 0 errors")
    assert_equal "info", get_log_line_class("Completed with no warnings")
    assert_equal "warning", get_log_line_class("0 errors, 2 warnings")
    assert_equal "error", get_log_line_class("Completed with 10 errors")
    assert_equal "error", get_log_line_class("ActiveRecord::StatementError raised")
  end

  test "get_log_line_class does not treat an unsuccessful line as a success" do
    assert_equal "", get_log_line_class("unsuccessful attempt")
  end

  test "get_log_line_class accepts nil and invalid bytes" do
    assert_equal "", get_log_line_class(nil)
    assert_equal "error", get_log_line_class("error \xFF")
  end

  test "calculate_log_stats returns zero counts for an empty log" do
    assert_equal({ errors: 0, warnings: 0, info: 0, success: 0 }, calculate_log_stats([]))
  end

  test "calculate_log_stats counts log categories" do
    lines = [
      { content: "ERROR failed" },
      { content: "warning retry" },
      { content: "info started" },
      { content: "successfully done" },
      { content: "unclassified" },
      { content: "unhandled exception" },
      { content: "fatal signal" },
      { content: "completed" },
      { content: "completed successfully" },
    ]

    assert_equal({ errors: 3, warnings: 1, info: 2, success: 2 }, calculate_log_stats(lines))
  end
end
