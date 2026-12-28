require "application_system_test_case"
require_relative "../support/system_test_helper"

# Browser coverage for sorting cards in a pile with Turbo-powered move buttons.
class CardSortingTest < ApplicationSystemTestCase
  def setup
    @user = users(:two)
    @other_user = users(:three)
    @admin_user = users(:one)
    @category = Category.create!(name: "Sorting Category", category_type: category_types(:one), published: true)
    @pile = @category.piles.create!(name: "Sorting Pile", user: @user, published: true)
    @cards = [
      create_sorted_card("Question 1", "Answer 1"),
      create_sorted_card("Question 2", "Answer 2"),
      create_sorted_card("Question 3", "Answer 3"),
    ]
  end

  test "guests and other users do not get the sorting buttons" do
    visit category_pile_path(@category, @pile)
    assert_no_selector "button[aria-label='Move up']"
    assert_no_selector "button[aria-label='Move down']"

    sign_in @other_user
    visit category_pile_path(@category, @pile)
    assert_no_selector "button[aria-label='Move up']"
    assert_no_selector "button[aria-label='Move down']"
  end

  test "rows are draggable for those who may update the pile" do
    visit category_pile_path(@category, @pile)
    assert_no_selector "tbody[data-controller='card-sort']"
    assert_no_selector "tr[draggable='true']"

    sign_in @user
    visit category_pile_path(@category, @pile)
    assert_selector "tbody[data-controller='card-sort']"
    assert_selector "tr[draggable='true']", count: 3
  end

  test "pile owner and admin get sorting buttons" do
    sign_in @user
    visit category_pile_path(@category, @pile)
    assert_selector "button[aria-label='Move up']", count: 3
    assert_selector "button[aria-label='Move down']", count: 3

    ui_sign_out
    # A late request from the page before could use up sign_in's one-time login.
    ui_sign_in @admin_user
    visit category_pile_path(@category, @pile)
    assert_selector "button[aria-label='Move up']", count: 3
    assert_selector "button[aria-label='Move down']", count: 3
  end

  test "moving a card up saves the new positions" do
    sign_in @user
    visit category_pile_path(@category, @pile)
    assert_equal [ "Question 1", "Question 2", "Question 3" ], row_heads

    within find("tr", text: "Question 2") do
      find("button[aria-label='Move up']").click
    end

    assert_selector "tbody tr:first-child", text: "Question 2"
    assert_equal [ "Question 2", "Question 1", "Question 3" ], database_heads
    assert_equal [ 1, 2, 3 ], database_positions

    visit category_pile_path(@category, @pile)
    assert_equal [ "Question 2", "Question 1", "Question 3" ], row_heads
  end

  test "moving a card down saves the new positions" do
    sign_in @user
    visit category_pile_path(@category, @pile)

    within find("tr", text: "Question 1") do
      find("button[aria-label='Move down']").click
    end

    assert_selector "tbody tr:first-child", text: "Question 2"
    assert_equal [ "Question 2", "Question 1", "Question 3" ], database_heads
    assert_equal [ 1, 2, 3 ], database_positions

    visit category_pile_path(@category, @pile)
    assert_equal [ "Question 2", "Question 1", "Question 3" ], row_heads
  end

  test "dragging a row to the top reorders the cards" do
    sign_in @user
    visit category_pile_path(@category, @pile)
    assert_equal [ "Question 1", "Question 2", "Question 3" ], row_heads

    drag_last_row_to_top

    # The controller posts the new order and reloads the page; the POST is
    # asynchronous, so wait for the change to reach the database.
    deadline = Capybara.default_max_wait_time.seconds.from_now
    sleep 0.05 while database_heads.first != "Question 3" && Time.current < deadline
    assert_selector "tbody tr:first-child", text: "Question 3"
    assert_equal [ "Question 3", "Question 1", "Question 2" ], database_heads
    assert_equal [ 1, 2, 3 ], database_positions

    visit category_pile_path(@category, @pile)
    assert_equal [ "Question 3", "Question 1", "Question 2" ], row_heads
  end

  test "a refused order is not left on the page" do
    sign_in @user
    visit category_pile_path(@category, @pile)
    assert_selector "tr[draggable='true']", count: 3
    @pile.update!(user: @other_user)

    drag_last_row_to_top

    # The page has loaded again, now for someone who may not sort.
    assert_no_selector "tr[draggable='true']"
    assert_equal [ "Question 1", "Question 2", "Question 3" ], row_heads
    assert_equal [ "Question 1", "Question 2", "Question 3" ], database_heads
  end

  private

  def drag_last_row_to_top
    # Capybara cannot do native HTML5 drags, so dispatch the events the
    # card-sort controller listens for, with a DataTransfer like a browser.
    page.execute_script(<<~JS)
      const rows = document.querySelectorAll("tbody tr")
      const dragged = rows[2]
      const target = rows[0]
      const transfer = new DataTransfer()
      dragged.dispatchEvent(new DragEvent("dragstart", { bubbles: true, dataTransfer: transfer }))
      const top = target.getBoundingClientRect().top
      target.dispatchEvent(new DragEvent("dragover", { bubbles: true, dataTransfer: transfer, clientY: top + 1 }))
      target.dispatchEvent(new DragEvent("drop", { bubbles: true, dataTransfer: transfer }))
    JS
  end

  def create_sorted_card(front, back)
    @pile.cards.create!(head: front, front: front, back: back, published: true)
  end

  def row_heads
    all("tbody tr").map { |row| row.find("td:nth-child(2)").text.strip }
  end

  def database_heads
    Card.where(pile: @pile).by_position.pluck(:head)
  end

  def database_positions
    Card.where(pile: @pile).by_position.pluck(:position)
  end
end
