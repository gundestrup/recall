require "test_helper"

# Verifies what each maintenance task actually DOES (not just that the button
# doesn't raise), plus who is allowed to trigger them.
class Admin::MaintenanceTasksBehaviourTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @admin = users(:one)
    @admin.roles << roles(:admin) unless @admin.roles.include?(roles(:admin))
  end

  def run_task(key)
    sign_in @admin
    post admin_run_maintenance_task_path, params: { task_id: key }
    assert_redirected_to admin_maintenance_path
    assert_nil flash[:alert], flash[:alert]
  end

  # --- slugs ---------------------------------------------------------------

  test "slugs_generate fills in missing slugs on every model" do
    [ CategoryType, Category, Pile, Card ].each do |model|
      assert model.count.positive?, "fixtures should provide #{model.name} rows"
      model.update_all(slug: nil)
    end

    run_task "slugs_generate"

    [ CategoryType, Category, Pile, Card ].each do |model|
      assert_equal 0, model.where(slug: nil).count, "#{model.name} rows still missing slugs"
    end
  end

  test "slugs_generate leaves existing slugs alone, so links to renamed records keep working" do
    kept = piles(:three)
    kept.update_columns(slug: "shared-link")
    missing = piles(:four)
    missing.update_columns(slug: nil)

    run_task "slugs_generate"

    assert_equal "shared-link", kept.reload.slug
    assert missing.reload.slug.present?
  end

  test "slugs_check reports missing slugs and does not change data" do
    Pile.update_all(slug: nil)
    before = Pile.pluck(:id, :slug)

    run_task "slugs_check"
    follow_redirect!

    assert_response :success
    assert_equal before, Pile.pluck(:id, :slug)
    assert_select ".message-header", text: /Check Slug Status/
    assert_match(/#{Pile.count}/, response.body) # Pile total shown in result JSON
  end

  # --- counter culture -----------------------------------------------------

  # counter_culture is declared on the child: Pile maintains Category#piles_count,
  # Card maintains Pile#cards_count.
  test "counter_culture_backfill_piles repairs the piles_count on categories" do
    Category.update_all(piles_count: 999)

    run_task "counter_culture_backfill_piles"

    Category.find_each do |category|
      assert_equal category.piles.count, category.piles_count, "category #{category.id} counter wrong"
    end
  end

  test "counter_culture_backfill_cards repairs the cards_count on piles" do
    Pile.update_all(cards_count: 999)

    run_task "counter_culture_backfill_cards"

    Pile.find_each do |pile|
      assert_equal pile.cards.count, pile.cards_count, "pile #{pile.id} counter wrong"
    end
  end

  test "counter_culture_backfill_all repairs piles and cards counters" do
    Pile.update_all(cards_count: 999)
    Category.update_all(piles_count: 999)

    run_task "counter_culture_backfill_all"

    Pile.find_each { |pile| assert_equal pile.cards.count, pile.cards_count }
    Category.find_each { |category| assert_equal category.piles.count, category.piles_count }
  end

  test "every configured task has a behaviour test" do
    covered = %w[slugs_generate slugs_check counter_culture_backfill_all
                 counter_culture_backfill_piles counter_culture_backfill_cards]
    assert_equal covered.sort, Admin::AdminController::MAINTENANCE_TASKS.keys.sort,
                 "a maintenance task was added or removed: add/update its behaviour test"
  end

  # --- authorization -------------------------------------------------------

  test "guests cannot run, truncate or delete" do
    post admin_run_maintenance_task_path, params: { task_id: "slugs_check" }
    assert_response :redirect
    assert_nil session[:last_task_result]

    post admin_truncate_log_path(log_file: "test.log")
    assert_response :redirect

    delete admin_delete_log_path(log_file: "nope.log")
    assert_response :redirect
  end

  test "non-admin users cannot run tasks or touch logs" do
    sign_in users(:two)
    scratch = Rails.root.join("log", "authz_scratch.log")
    File.write(scratch, "keep me\n")

    post admin_run_maintenance_task_path, params: { task_id: "slugs_generate" }
    assert_response :redirect
    assert_nil session[:last_task_result]

    post admin_truncate_log_path(log_file: "authz_scratch.log")
    assert_response :redirect
    assert_equal "keep me\n", File.read(scratch)

    delete admin_delete_log_path(log_file: "authz_scratch.log")
    assert_response :redirect
    assert scratch.exist?
  ensure
    FileUtils.rm_f(scratch)
  end
end
