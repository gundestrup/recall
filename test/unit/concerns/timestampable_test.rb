require "test_helper"

class TimestampableTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @category = categories(:one)
    @category_type = category_types(:one)
    @now = Time.current

    travel_to @now do
      @old_category = Category.create!(name: "Timestamp Old Category", category_type: @category_type,
        created_at: @now - 2.weeks, updated_at: @now - 2.weeks)
      @recent_category = Category.create!(name: "Timestamp Recent Category", category_type: @category_type,
        created_at: @now - 3.days, updated_at: @now - 1.day)
      @today_category = Category.create!(name: "Timestamp Today Category", category_type: @category_type,
        created_at: @now, updated_at: @now)
      @updated_category = Category.create!(name: "Timestamp Updated Category", category_type: @category_type,
        created_at: @now - 2.days, updated_at: @now - 1.hour)
    end

    travel_to @now do
      @old_pile = @category.piles.create!(name: "Timestamp Old", user: @user,
        created_at: @now - 2.weeks, updated_at: @now - 2.weeks)
      @recent_pile = @category.piles.create!(name: "Timestamp Recent", user: @user,
        created_at: @now - 3.days, updated_at: @now - 1.day)
      @today_pile = @category.piles.create!(name: "Timestamp Today", user: @user,
        created_at: @now, updated_at: @now)
      @updated_pile = @category.piles.create!(name: "Timestamp Updated", user: @user,
        created_at: @now - 2.days, updated_at: @now - 1.hour)
    end
  end

  test "timestamp scopes order persisted records and class methods limit them" do
    ids = [ @old_category, @recent_category, @today_category, @updated_category ].map(&:id)
    assert_equal [ @today_category, @updated_category, @recent_category, @old_category ], Category.recent.where(id: ids).to_a
    assert_equal [ @today_category, @updated_category, @recent_category, @old_category ], Category.recently_updated.where(id: ids).to_a

    pile_ids = [ @old_pile, @recent_pile, @today_pile, @updated_pile ].map(&:id)
    assert_equal [ @today_pile, @updated_pile, @recent_pile, @old_pile ], Pile.recent.where(id: pile_ids).to_a
    assert_equal [ @today_pile, @updated_pile ], Pile.recent(2).where(id: pile_ids).to_a
    assert_equal [ @today_pile, @updated_pile ], Pile.recently_updated(2).where(id: pile_ids).to_a
  end
end
