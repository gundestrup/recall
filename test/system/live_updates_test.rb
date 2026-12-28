require "application_system_test_case"

# Checks that Turbo Stream broadcasts reach a signed-in browser without a reload.
# The suite normally uses the in-memory "test" cable adapter, which never reaches a browser,
# so these tests switch to the in-process async adapter for their duration.
class LiveUpdatesTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper

  setup do
    @owner = users(:two)
    @category = Category.create!(name: "Live Category", category_type: category_types(:one), published: true)
    @pile = @category.piles.create!(name: "Live Pile", user: @owner, published: true)
    @card = @pile.cards.create!(head: "Live Card", front: "Q", back: "A", published: true)
    use_cable_adapter("async")
  end

  teardown { use_cable_adapter("test") }

  test "a card deleted elsewhere disappears from an open pile page" do
    quick_sign_in(@owner)
    visit category_pile_path(@category, @pile)
    assert_text "Live Card"
    assert_selector "turbo-cable-stream-source[connected]", visible: :all, minimum: 1, wait: 15

    @card.destroy
    assert_no_text "Live Card", wait: 15
  end

  test "a card created elsewhere appears on an open pile page" do
    quick_sign_in(@owner)
    visit category_pile_path(@category, @pile)
    assert_selector "turbo-cable-stream-source[connected]", visible: :all, minimum: 1, wait: 15

    perform_enqueued_jobs { @pile.cards.create!(head: "Arrived live", front: "Q2", back: "A2", published: true) }
    assert_text "Arrived live", wait: 15
  end

  test "the first card appears on an open empty pile, with the owner's buttons" do
    @card.destroy
    quick_sign_in(@owner)
    visit category_pile_path(@category, @pile)
    assert_text "This pile has no cards yet."
    assert_selector "turbo-cable-stream-source[connected]", visible: :all, minimum: 1, wait: 15

    perform_enqueued_jobs { @pile.cards.create!(head: "Very first", front: "Q", back: "A", published: true) }

    within("tr", text: "Very first", wait: 15) do
      assert_selector "a[aria-label='Edit']"
      assert_selector "button[aria-label='Delete']"
      assert_selector "input[aria-label='Published']"
    end
    assert_no_text "This pile has no cards yet."
  end

  test "a card added to another pile does not appear on this one" do
    other_pile = @category.piles.create!(name: "Other Pile", user: @owner, published: true)
    quick_sign_in(@owner)
    visit category_pile_path(@category, @pile)
    assert_selector "turbo-cable-stream-source[connected]", visible: :all, minimum: 1, wait: 15

    perform_enqueued_jobs do
      other_pile.cards.create!(head: "Belongs elsewhere", front: "Q", back: "A", published: true)
      @pile.cards.create!(head: "Belongs here", front: "Q", back: "A", published: true)
    end

    assert_text "Belongs here", wait: 15
    assert_no_text "Belongs elsewhere"
  end

  test "a card added with the panel to an empty pile appears once, with its buttons" do
    @card.destroy
    quick_sign_in(@owner)
    visit category_pile_path(@category, @pile)
    click_link "Add new card to this pile"
    fill_in "Head", with: "From the panel"
    click_button "Save card"

    assert_selector "tr", text: "From the panel", count: 1, wait: 15
    within("tr", text: "From the panel") { assert_selector "a[aria-label='Edit']" }
    assert_no_text "This pile has no cards yet."
  end

  private

  def use_cable_adapter(name)
    ActionCable.server.config.cable = { "adapter" => name }
    ActionCable.server.restart
  end
end
