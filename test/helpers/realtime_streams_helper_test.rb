require "test_helper"

class RealtimeStreamsHelperTest < ActionView::TestCase
  include RealtimeStreamsHelper

  setup do
    @private_pile = piles(:one)
    @public_pile = piles(:three)
    @owner = users(:three)
    @admin = users(:one)
    @current_user = nil
  end

  def current_user
    @current_user
  end

  def user_signed_in?
    current_user.present?
  end

  # The real rules, not a stand-in: can?(:manage, Pile) is true for any user who can manage some pile.
  def can?(...)
    Ability.new(current_user).can?(...)
  end

  test "admin viewing a private pile subscribes to the admin card stream" do
    @current_user = @admin

    assert_includes realtime_streams_for(@private_pile), [ :admin, :cards ]
  end

  test "a regular user viewing a public pile gets the public card stream only" do
    @current_user = @owner

    streams = realtime_streams_for(@public_pile)

    assert_includes streams, [ :public, :cards ]
    assert_not_includes streams, [ @owner, :cards ]
  end

  test "only admins get admin streams, which carry everyone's drafts" do
    resources = [ Category, CategoryType, Pile, Card, @public_pile, @private_pile, categories(:one), cards(:four) ]

    [ users(:two), @owner, nil ].each do |user|
      @current_user = user
      streams = resources.flat_map { |resource| realtime_streams_for(resource) }
      assert_empty streams.select { |stream| stream.first == :admin }, "user: #{user&.name.inspect}"
    end

    @current_user = @admin
    assert_includes realtime_streams_for(Pile), [ :admin, :piles ]
  end

  test "an owner viewing their own public pile gets only their own streams" do
    @current_user = users(:two)

    assert_equal [ [ @current_user, :piles ], [ @current_user, :cards ] ], realtime_streams_for(piles(:four))
  end

  test "a pile owner gets their card stream when CanCanCan grants read" do
    @current_user = @owner
    private_pile = Pile.new(user: @current_user, category: categories(:three), published: false)

    assert_includes realtime_streams_for(private_pile), [ @current_user, :cards ]
  end
end
