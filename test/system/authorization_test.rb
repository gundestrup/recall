require "application_system_test_case"

# What an admin may do with another user's pile, compared with an ordinary user. Owners and guests are covered by
# card_workflow_test.rb and resource_management_test.rb.
class AuthorizationTest < ApplicationSystemTestCase
  setup do
    @category = Category.create!(name: "Test Category", category_type: category_types(:one), published: true)
    @pile = @category.piles.create!(name: "User's Pile", user: users(:two), published: true)
    @card = @pile.cards.create!(head: "Test Card", front: "Question", back: "Answer", published: true)
  end

  test "an admin edits another user's pile, which keeps its owner" do
    quick_sign_in(users(:one))
    visit category_pile_path(@category, @pile)
    click_link "Edit pile"
    fill_in "Name", with: "Corrected Pile"
    find("main form button[type=submit]").click

    assert_selector "h1", text: "Corrected Pile"
    assert_equal [ "Corrected Pile", users(:two) ], [ @pile.reload.name, @pile.user ]
  end

  test "an ordinary user cannot open the forms of another user's pile" do
    quick_sign_in(users(:three))

    [ edit_category_pile_path(@category, @pile), edit_category_pile_card_path(@category, @pile, @card) ].each do |path|
      visit path
      assert_text "You are not authorized"
      assert_current_path root_path
    end
  end
end
