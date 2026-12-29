require "test_helper"

class OwnableTest < ActiveSupport::TestCase
  fixtures :users, :categories, :piles, :cards, :category_types

  include SharedTestHelper

  def setup
    setup_authenticated_user
    setup_test_data
  end

  test "Pile has the ownership association provided by Ownable" do
    assert_equal @user, @pile.user
    assert_equal @user.id, @pile.user_id
  end

  test "recent scope orders owned piles newest first" do
    old_pile = @category.piles.create!(
      name: "Old Ownable Test Pile",
      user: @user,
      created_at: 1.day.ago,
      updated_at: 1.day.ago
    )
    recent_pile = @category.piles.create!(
      name: "Recent Ownable Test Pile",
      user: @user,
      created_at: 1.hour.ago,
      updated_at: 1.hour.ago
    )

    recent_piles = @user.piles.recent(10)

    assert_operator recent_piles.index(recent_pile), :<, recent_piles.index(old_pile)
  end

  test "user owns its pile and can manage it" do
    assert @user.owns?(@pile)
  end

  test "non-owner cannot own or manage another user's pile" do
    other_user = users(:three)
    other_pile = piles(:one)

    assert_not other_user.owns?(other_pile)
  end

  test "card ownership is derived through its pile" do
    assert_equal @pile, @card.pile
    assert_equal @user, @card.owner
    assert_equal @user, @card.user
    assert @user.owns?(@card)
    assert_not users(:three).owns?(@card)
  end

  test "admin can own and manage another user's pile and card" do
    assert @admin.admin?
    assert @admin.owns?(@pile)
    assert @admin.owns?(@card)
  end

  test "unsupported resources are not owned by a non-admin user" do
    category = categories(:one)

    assert_not category.respond_to?(:user_id)
    assert_not @user.owns?(category)
  end

  test "admin access also applies to unsupported resources" do
    assert @admin.owns?(categories(:one))
  end
end
