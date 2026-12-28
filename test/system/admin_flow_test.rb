require "application_system_test_case"

# Click-through tests for the admin area (dashboard, users, maintenance, performance).
class AdminFlowTest < ApplicationSystemTestCase
  setup do
    @admin = users(:one)
    @member = users(:three)
  end

  test "non-admins and guests cannot open the admin area" do
    visit admin_root_path
    assert_current_path new_user_session_path
    assert_no_text(/admin dashboard/i)

    quick_sign_in(users(:two))
    visit admin_root_path
    assert_no_selector "h1", text: /admin/i
  end

  test "dashboard shows status panels and its quick links open their pages" do
    quick_sign_in(@admin)
    visit admin_root_path
    assert_text "Background Jobs"
    assert_text "Database"

    click_link "Manage users", match: :first
    assert_current_path admin_users_path

    visit admin_root_path
    click_link "System maintenance"
    assert_current_path admin_maintenance_path

    visit admin_root_path
    click_link "Browse categories"
    assert_current_path categories_path

    visit admin_root_path
    click_link "Search content"
    assert_current_path search_index_path
  end

  test "user list shows users and admin can promote then demote a user after confirming" do
    quick_sign_in(@admin)
    visit admin_users_path(search: @member.email)
    row = find("#user_row_#{@member.id}")
    assert row.has_text?(@member.email)
    assert row.has_selector?(".tag", text: "User")

    accept_confirm { row.find("button[aria-label^='Make']").click }
    assert_selector "#user_row_#{@member.id} .tag", text: "Admin"
    assert @member.reload.admin?

    accept_confirm { find("#user_row_#{@member.id} button[aria-label^='Remove admin']").click }
    assert_selector "#user_row_#{@member.id} .tag", text: "User"
    assert_not @member.reload.admin?
  end

  test "dismissing the promote confirmation changes nothing" do
    quick_sign_in(@admin)
    visit admin_users_path(search: @member.email)
    dismiss_confirm { find("#user_row_#{@member.id} button[aria-label^='Make']").click }
    assert_not @member.reload.admin?
  end

  test "admin cannot delete themselves from the user list" do
    quick_sign_in(@admin)
    visit admin_users_path
    assert_no_selector "#user_row_#{@admin.id} button[aria-label^='Delete user']"
  end

  test "admin deletes a user after confirming" do
    quick_sign_in(@admin)
    visit admin_users_path(search: @member.email)
    accept_confirm { find("#user_row_#{@member.id} button[aria-label^='Delete user']").click }

    assert_no_selector "#user_row_#{@member.id}"
    assert_not User.exists?(@member.id)
  end

  test "maintenance page opens and links through to the log viewer" do
    quick_sign_in(@admin)
    visit admin_maintenance_path
    assert_text(/maintenance/i)
    click_link "View Logs"
    assert_current_path admin_maintenance_logs_path, ignore_query: true
  end

  test "every maintenance Run Task button succeeds for an admin" do
    quick_sign_in(@admin)
    visit admin_maintenance_path
    count = Admin::AdminController::MAINTENANCE_TASKS.size
    assert_button "Run Task", count: count

    Admin::AdminController::MAINTENANCE_TASKS.each_key do |key|
      visit admin_maintenance_path
      within(find("form:has(input[name='task_id'][value='#{key}'])")) do
        check "confirm" if has_field?("confirm", wait: 0)
        click_button "Run Task"
      end
      assert_text "completed successfully"
      assert_no_text "failed:"
    end
  end

  test "maintenance page links (Manage Logs, View) open the log viewer" do
    quick_sign_in(@admin)
    visit admin_maintenance_path

    click_link "Manage Logs"
    assert_current_path admin_maintenance_logs_path, ignore_query: true
    assert_text "Log Files"

    visit admin_maintenance_path
    within(find("tr", text: "test.log", match: :first)) { click_link "View" }
    assert_current_path admin_maintenance_logs_path, ignore_query: true
    assert_equal "test.log", find("#log_file").value

    click_link "Back to Maintenance"
    assert_current_path admin_maintenance_path
  end

  test "log viewer: selecting a log, Download link and statistics" do
    scratch = Rails.root.join("log", "click_scratch_#{Process.pid}.log")
    File.write(scratch, "I, INFO hello\nE, ERROR boom\n")
    quick_sign_in(@admin)
    visit admin_maintenance_logs_path

    select scratch.basename.to_s, from: "log_file"
    click_button "View Log"
    assert_text "boom"
    assert_selector "a[href*='logs.text'][href*='#{scratch.basename}']", text: "Download"
    assert_text "Log Statistics"
  ensure
    FileUtils.rm_f(scratch)
  end

  test "admin truncates test.log from the maintenance table after confirming" do
    quick_sign_in(@admin)
    visit admin_maintenance_path
    within(find("tr", text: "test.log", match: :first)) do
      accept_confirm { click_button "Truncate" }
    end
    assert_text "truncated successfully"
  end

  test "dismissing the truncate confirmation leaves the log alone" do
    quick_sign_in(@admin)
    visit admin_maintenance_logs_path(log_file: "test.log")
    dismiss_confirm { click_button "Truncate Log" }
    assert_no_text "truncated successfully"
  end

  test "admin truncates from the log viewer after confirming" do
    quick_sign_in(@admin)
    visit admin_maintenance_logs_path(log_file: "test.log")
    accept_confirm { click_button "Truncate Log" }
    assert_text "truncated successfully"
  end

  test "admin deletes a non-current log from the maintenance table after confirming" do
    scratch = Rails.root.join("log", "click_delete_table_#{Process.pid}.log")
    File.write(scratch, "x\n")
    quick_sign_in(@admin)
    visit admin_maintenance_path
    within(find("tr", text: scratch.basename.to_s)) do
      assert_no_button "Truncate"
      accept_confirm { click_button "Delete" }
    end
    assert_text "deleted successfully"
    assert_not scratch.exist?
  ensure
    FileUtils.rm_f(scratch)
  end

  test "admin deletes a non-current log from the log viewer, and can cancel" do
    scratch = Rails.root.join("log", "click_delete_viewer_#{Process.pid}.log")
    File.write(scratch, "x\n")
    quick_sign_in(@admin)
    visit admin_maintenance_logs_path(log_file: scratch.basename.to_s)

    dismiss_confirm { click_button "Delete Log" }
    assert scratch.exist?

    accept_confirm { click_button "Delete Log" }
    assert_text "deleted successfully"
    assert_not scratch.exist?
  ensure
    FileUtils.rm_f(scratch)
  end

  test "current logs offer Truncate, never Delete" do
    quick_sign_in(@admin)
    visit admin_maintenance_logs_path(log_file: "test.log")
    assert_button "Truncate Log"
    assert_no_button "Delete Log"
  end

  test "performance details page opens from the dashboard" do
    quick_sign_in(@admin)
    visit admin_root_path
    click_link "Performance details"
    assert_current_path admin_yjit_performance_path
  end
end
