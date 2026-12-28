require "test_helper"

class CanCanCanLoadingTest < ActiveSupport::TestCase
  fixtures :users, :roles, :user_roles, :categories, :piles

  test "CanCanCan evaluates the application's ability rules" do
    guest_ability = Ability.new(nil)
    user_ability = Ability.new(users(:two))
    admin_ability = Ability.new(users(:one))

    assert guest_ability.can?(:read, piles(:four))
    assert_not guest_ability.can?(:read, piles(:six))
    assert_not user_ability.can?(:update, piles(:six))
    assert user_ability.can?(:read, piles(:six))
    assert_not user_ability.can?(:destroy, piles(:one))
    assert admin_ability.can?(:destroy, piles(:six))
  end

  test "load_resource finds a record by its slug and by its id" do
    adapter = CanCan::ModelAdapters::AbstractAdapter.adapter_class(Pile)
    pile = piles(:four).category.piles.create!(name: "Found by slug", user: users(:two))

    assert_equal "found-by-slug", pile.slug
    assert_equal pile, adapter.find(Pile, pile.slug)
    assert_equal pile, adapter.find(Pile, pile.id)
    assert_equal pile, adapter.find(pile.category.piles, pile.slug)
    assert_equal users(:two), adapter.find(User, users(:two).id)
  end

  test "CanCanCan raises AccessDenied for a forbidden action" do
    ability = Ability.new(nil)

    error = assert_raises(CanCan::AccessDenied) do
      ability.authorize!(:destroy, piles(:four))
    end

    assert_equal :destroy, error.action
    assert_equal piles(:four), error.subject
  end
end
