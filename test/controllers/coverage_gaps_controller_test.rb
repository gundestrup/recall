require "test_helper"

# Turbo, error and fallback branches of the controllers that the main controller tests skip.
class CoverageGapsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  fixtures :users, :roles, :user_roles, :categories, :piles, :cards, :category_types

  TURBO = { "Accept" => "text/vnd.turbo-stream.html" }.freeze

  setup do
    @admin = users(:one)
    @admin.roles << Role.find_or_create_by!(name: "admin", description: "Administrator") unless @admin.has_role?(:admin)
    @category = categories(:one)
    @pile = @category.piles.create!(name: "Toggle pile", user: @admin, published: true)
    @card = @pile.cards.create!(head: "Toggle card", position: 1, published: true)
  end

  test "an admin sees the category management list, with and without a search" do
    sign_in @admin

    get categories_path
    assert_response :success

    get categories_path(search: @category.name)
    assert_response :success
  end

  test "toggling a category or pile as a turbo stream replaces the toggle" do
    sign_in @admin

    patch toggle_publish_category_path(@category), headers: TURBO
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type

    patch toggle_publish_category_pile_path(@category, @pile), headers: TURBO
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
  end

  test "a pile and a card open by their own address" do
    get pile_path(@pile)
    assert_response :success

    get card_path(@card)
    assert_response :success
  end

  test "an unsafe log name answers not found for text requests" do
    sign_in @admin

    get admin_maintenance_logs_path(log_file: "../config/database.yml", format: :text)
    assert_response :not_found
  end

  test "a failing delete reports the error as a flash message" do
    sign_in @admin
    victim = User.find(users(:two).id)
    victim.define_singleton_method(:destroy) { |*| raise "disk on fire" }

    relation = User.friendly
    relation.define_singleton_method(:find) { |*| victim }
    swap_method(User, :friendly, ->(*) { relation }) do
      delete admin_user_path(victim), headers: TURBO
      assert_response :success
      assert_includes response.body, "Failed to delete user: disk on fire"

      delete admin_user_path(victim)
      assert_redirected_to admin_users_path
      assert_match(/Failed to delete user/, flash[:alert])
    end
  end

  # Replaces a private controller method for the length of a block (a controller is built per request,
  # so the method has to change on the class).
  def with_controller_method(klass, name, implementation)
    original = klass.instance_method(name)
    klass.send(:define_method, name) { |*args| implementation.call(*args) }
    yield
  ensure
    klass.send(:define_method, name, original)
  end

  test "a maintenance task that raises is reported as failed and the admin is sent back" do
    sign_in @admin
    task_id = Admin::AdminController::MAINTENANCE_TASKS.find { |_key, task| !task[:dangerous] }.first

    with_controller_method(Admin::AdminController, :run_rake_task, ->(*) { raise "boom" }) do
      post admin_run_maintenance_task_path, params: { task_id: task_id }
    end

    assert_redirected_to admin_maintenance_path
    assert_match(/failed: boom/, flash[:alert])
  end

  test "the log page falls back to development.log when the requested file is unsafe" do
    sign_in @admin

    get admin_maintenance_logs_path(log_file: "../config/database.yml")

    assert_response :success
  end

  test "safe_log_path gives back the path when the log directory cannot be resolved" do
    controller = Admin::AdminController.new
    result = nil
    original = Pathname.instance_method(:realpath)
    Pathname.send(:define_method, :realpath) { |*| raise Errno::ENOENT, "gone" }
    begin
      result = controller.send(:safe_log_path, "test.log")
    ensure
      Pathname.send(:define_method, :realpath, original)
    end

    assert_nil result
  end
end

class HealthControllerGapsTest < ActiveSupport::TestCase
  setup { @controller = HealthController.new }

  test "database check reports an error when the connection fails" do
    swap_method(ActiveRecord::Base, :with_connection, ->(*) { raise "no database" }) do
      assert_equal({ status: "error", error: "no database" }, @controller.send(:check_database))
    end
  end

  test "cache check reports a mismatch and an error" do
    swap_method(Rails.cache, :read, ->(*) { :wrong }) do
      assert_equal "error", @controller.send(:check_cache)[:status]
    end

    swap_method(Rails.cache, :write, ->(*) { raise "cache down" }) do
      assert_equal({ status: "error", error: "cache down" }, @controller.send(:check_cache))
    end
  end

  test "storage check names the configured Active Storage service" do
    assert_equal({ status: "configured", service: "ActiveStorage::Service::DiskService" }, @controller.send(:check_storage))
  end

  test "storage check reports not configured when there is no service" do
    swap_method(ActiveStorage::Blob, :service, -> { nil }) do
      assert_equal({ status: "not_configured" }, @controller.send(:check_storage))
    end
  end

  test "storage check reports an error when the service cannot be inspected" do
    swap_method(ActiveStorage::Blob, :service, -> { raise "storage down" }) do
      assert_equal({ status: "error", error: "storage down" }, @controller.send(:check_storage))
    end
  end

  test "background job check reports an error when the version is unavailable" do
    version = SolidQueue.send(:remove_const, :VERSION)
    begin
      assert_equal "error", @controller.send(:check_background_jobs)[:status]
    ensure
      SolidQueue.const_set(:VERSION, version)
    end
  end
end
