# frozen_string_literal: true

require "test_helper"

# The log page shows the newest lines first and must stay fast for a log of any size.
class Admin::LogTailTest < ActiveSupport::TestCase
  setup { @log = Rails.root.join("log", "log_tail_#{Process.pid}.log") }
  teardown { FileUtils.rm_f(@log) }

  test "shows the last lines, newest first, with their line numbers" do
    @log.write((1..250).map { |number| "line #{number}\n" }.join)

    entries = read
    assert_equal 100, entries.size
    assert_equal [ 250, "line 250" ], entries.first.values_at(:line_number, :content)
    assert_equal [ 151, "line 151" ], entries.last.values_at(:line_number, :content)
  end

  test "handles short logs, a last line without a line break, and bytes that are not UTF-8" do
    @log.binwrite("one\n\xFFtwo")

    assert_equal [ [ 2, "\uFFFDtwo" ], [ 1, "one" ] ], read.map { |entry| entry.values_at(:line_number, :content) }
    @log.write("")
    assert_equal [], read
  end

  test "reads only the end of a large log" do
    line = "#{'x' * 99}\n"
    @log.write(line * 300_000)

    before = GC.stat(:total_allocated_objects)
    entries = read
    allocated = GC.stat(:total_allocated_objects) - before

    assert_equal 300_000, entries.first[:line_number]
    assert_equal 100, entries.size
    assert_operator allocated, :<, 50_000
  end

  private

  def read
    Admin::AdminController.new.send(:get_log_content, @log.basename.to_s)
  end
end
