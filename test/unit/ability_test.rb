require "test_helper"

class AbilityTest < ActiveSupport::TestCase
  fixtures :users, :roles, :user_roles, :categories, :piles, :cards, :category_types

  def setup
    @user = users(:two)
    @admin = users(:one)
    @guest_ability = Ability.new(nil)
    @user_ability = Ability.new(@user)
    @admin_ability = Ability.new(@admin)

    @public_category = categories(:one)
    @private_category = categories(:three)
    @public_pile = piles(:four)
    @private_pile = piles(:six) # owned by @user
    @other_private_pile = piles(:one) # owned by @admin
    @public_card = cards(:four)
    @private_card = cards(:nine) # belongs to @private_pile
    @other_card = cards(:one) # belongs to @other_private_pile
  end

  test "guest can read and learn public resources but not private resources" do
    assert_can @guest_ability, :read, @public_category
    assert_cannot @guest_ability, :read, @private_category
    assert_can @guest_ability, :read, @public_pile
    assert_cannot @guest_ability, :read, @private_pile
    assert_can @guest_ability, :read, @public_card
    assert_cannot @guest_ability, :read, @private_card

    assert_can @guest_ability, :learn, @public_pile
    assert_cannot @guest_ability, :learn, @private_pile
    assert_can @guest_ability, :read, :feeds
  end

  test "guest can export only a public pile and cannot import or mutate content" do
    assert_can @guest_ability, :export, @public_pile
    assert_cannot @guest_ability, :export, @private_pile
    assert_cannot @guest_ability, :import, @public_pile

    [ @public_category, @public_pile, @public_card ].each do |resource|
      assert_cannot @guest_ability, :create, resource.class
      assert_cannot @guest_ability, :update, resource
      assert_cannot @guest_ability, :destroy, resource
    end
  end

  test "regular user can access owned private resources and public resources" do
    assert_can @user_ability, :read, @public_category
    assert_can @user_ability, :read, @public_pile
    assert_can @user_ability, :read, @public_card
    assert_can @user_ability, :read, @private_pile
    assert_can @user_ability, :read, @private_card
    assert_cannot @user_ability, :read, @other_private_pile
    assert_cannot @user_ability, :read, @other_card

    assert_can @user_ability, :learn, @private_pile
    assert_can @user_ability, :learn, @public_pile
    assert_cannot @user_ability, :learn, @other_private_pile
  end

  test "regular user can create piles only in public categories" do
    assert_can @user_ability, :create, Pile.new(category: @public_category)
    assert_cannot @user_ability, :create, Pile.new(category: @private_category)
    assert_cannot @user_ability, :create, Card.new(pile: @private_pile)
    assert_cannot @user_ability, :create, Card.new(pile: @other_private_pile)
    assert_cannot @user_ability, :create, Category
  end

  test "regular user can manage owned piles and cards but not others' resources" do
    assert_can @user_ability, :update, @public_pile
    assert_can @user_ability, :update, @public_card

    [ @private_pile, @private_card ].each do |resource|
      assert_can @user_ability, :read, resource
      %i[update destroy].each do |action|
        assert_cannot @user_ability, action, resource
      end
    end

    assert_can @user_ability, :export, @private_pile
    assert_cannot @user_ability, :import, @private_pile
    assert_cannot @user_ability, :export, @other_private_pile
    assert_cannot @user_ability, :import, @other_private_pile

    assert_cannot @user_ability, :update, @other_private_pile
    assert_cannot @user_ability, :destroy, @other_private_pile
    assert_cannot @user_ability, :update, @other_card
    assert_cannot @user_ability, :destroy, @other_card
    assert_cannot @user_ability, :destroy, @public_category
  end

  test "unpublished category types hide descendants and block owner management" do
    @category_type = category_types(:one)
    @category_type.update!(published: false)
    category = categories(:one)
    pile = piles(:four)
    card = cards(:four)

    assert_cannot @guest_ability, :read, category
    assert_cannot @guest_ability, :read, pile
    assert_cannot @guest_ability, :read, card
    assert_can @user_ability, :read, pile
    assert_can @user_ability, :read, card
    assert_cannot @user_ability, :update, pile
    assert_cannot @user_ability, :update, card
    assert_cannot @user_ability, :import, pile
  end

  test "regular user can export public piles" do
    assert_can @user_ability, :export, @public_pile
    assert_cannot @user_ability, :export, @other_private_pile
  end

  test "admin can manage private and public resources and use admin actions" do
    [ @private_category, @private_pile, @private_card, @other_card ].each do |resource|
      %i[read create update destroy].each do |action|
        assert_can @admin_ability, action, resource
      end
    end

    assert_can @admin_ability, :manage, :all
    assert_can @admin_ability, :access, :admin
    assert_can @admin_ability, :access, :health_monitoring
    assert_can @admin_ability, :manage, :background_jobs
    assert_can @admin_ability, :export, @private_pile
    assert_can @admin_ability, :import, @other_private_pile
  end

  test "ability treats an unpersisted non-admin user as a guest" do
    ability = Ability.new(User.new)

    assert_can ability, :read, @public_pile
    assert_cannot ability, :update, @public_pile
    assert_cannot ability, :import, @public_pile
  end

  private

  def assert_can(ability, action, resource)
    assert ability.can?(action, resource), "expected #{action} on #{resource.inspect} to be allowed"
  end

  def assert_cannot(ability, action, resource)
    assert_not ability.can?(action, resource), "expected #{action} on #{resource.inspect} to be denied"
  end
end
