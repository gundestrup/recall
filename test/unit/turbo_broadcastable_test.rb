require "test_helper"
require "turbo/broadcastable/test_helper"

class TurboBroadcastableTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include Turbo::Broadcastable::TestHelper

  setup do
    @category_type = category_types(:one)
    @user = users(:two)
  end

  test "persisting a public category broadcasts an append to the public stream" do
    category = nil

    streams = capture_turbo_stream_broadcasts([ :public, :categories ]) do
      perform_enqueued_jobs do
        category = Category.create!(name: "Broadcast category", category_type: @category_type, published: true)
      end
    end

    assert_equal [ "append" ], streams.map { |stream| stream["action"] }
    assert_equal "categories-list", streams.first["target"]
    assert_includes streams.first.to_html, category.name
  end

  test "persisting a published category under an unpublished type stays private" do
    @category_type.update!(published: false)
    streams = capture_turbo_stream_broadcasts([ :public, :categories ]) do
      perform_enqueued_jobs do
        Category.create!(name: "Hidden type category", category_type: @category_type, published: true)
      end
    end

    assert_empty streams
  end

  test "persisting a private pile broadcasts to its owner stream but not the public stream" do
    category = categories(:three)
    pile = nil

    owner_streams = capture_turbo_stream_broadcasts([ @user, :piles ]) do
      perform_enqueued_jobs do
        pile = category.piles.create!(name: "Private broadcast pile", user: @user, published: false)
      end
    end

    assert_equal [ "append" ], owner_streams.map { |stream| stream["action"] }
    assert_equal "piles-list", owner_streams.first["target"]
    assert_includes owner_streams.first.to_html, pile.name
    assert_no_turbo_stream_broadcasts([ :public, :piles ])
  end

  test "persisting a public card broadcasts to the public and owner streams" do
    pile = piles(:one)
    pile.update!(published: true)
    card = nil

    public_streams = capture_turbo_stream_broadcasts([ :public, :cards ]) do
      owner_streams = capture_turbo_stream_broadcasts([ pile.user, :cards ]) do
        perform_enqueued_jobs do
          card = pile.cards.create!(head: "Broadcast card", published: true)
        end
      end

      assert_equal [ "append" ], owner_streams.map { |stream| stream["action"] }
    end

    assert_equal [ "append" ], public_streams.map { |stream| stream["action"] }
    assert_equal pile.cards_list_id, public_streams.first["target"]
    assert_includes public_streams.first.to_html, card.head
  end

  test "a card broadcast carries the buttons its receiver may use" do
    pile = categories(:one).piles.create!(name: "Buttons pile", user: @user, published: true)
    card = nil
    broadcast = lambda do |stream, &change|
      capture_turbo_stream_broadcasts([ stream, :cards ]) { perform_enqueued_jobs(&change) }.sole.to_html
    end

    { @user => true, :admin => true, :public => false }.each do |stream, buttons|
      created = broadcast.call(stream) { card = pile.cards.create!(head: "Card for #{stream.class} #{stream.to_param}", published: true) }
      updated = broadcast.call(stream) { card.update!(note: "changed") }
      [ created, updated ].each do |html|
        assert_equal buttons, html.include?('aria-label="Edit"'), "edit button for #{stream.inspect}"
        assert_equal buttons, html.include?('aria-label="Published"'), "publish control for #{stream.inspect}"
      end
    end
  end

  test "a category type stays on the admin list when it is unpublished" do
    streams = capture_turbo_stream_broadcasts([ :admin, :category_types ]) do
      perform_enqueued_jobs { @category_type.update!(published: false) }
    end

    assert_equal [ "replace" ], streams.map { |stream| stream["action"] }
    assert_includes streams.first.to_html, 'aria-label="Edit"'
  end

  test "updating a persisted record broadcasts replace and unpublishing removes it publicly" do
    category = categories(:one)

    replace_streams = capture_turbo_stream_broadcasts([ :public, :categories ]) do
      perform_enqueued_jobs { category.update!(name: "Updated broadcast category") }
    end
    assert_equal [ "replace" ], replace_streams.map { |stream| stream["action"] }

    remove_streams = capture_turbo_stream_broadcasts([ :public, :categories ]) do
      perform_enqueued_jobs { category.update!(published: false) }
    end
    assert_equal [ "remove" ], remove_streams.map { |stream| stream["action"] }
  end
end
