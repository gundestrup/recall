require "test_helper"

# Small branches that the larger suites do not reach: model predicates, helper fallbacks and the
# broadcast guard.
class CoverageGapsTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @category = categories(:one)
    @pile = @category.piles.create!(name: "Gap pile", user: @user, published: true)
    @card = @pile.cards.create!(head: "Gap card", position: 1, published: true)
  end

  test "card names its category and previews its text" do
    assert_equal @category.name, @card.category_name

    @card.back = "Only back text"
    assert_equal "Only back text", @card.content_preview

    @card.front = "Front text wins"
    assert_equal "Front tex...", @card.content_preview(12)
  end

  test "card is public only when it and its pile are public" do
    assert_equal @card.published? && @pile.public?, @card.public?
    assert_equal !@card.public?, @card.private?

    @card.published = false
    assert_not @card.public?
    assert @card.private?
  end

  test "pile exposes its card counter" do
    assert_equal @pile.cards_count, @pile.card_count
  end

  test "an unknown broadcast action is rejected" do
    @card.define_singleton_method(:realtime_broadcast_operations) { |_event| [ { stream: :gap, action: :explode } ] }

    error = assert_raises(ArgumentError) { @card.send(:broadcast_realtime_operations, :create) }
    assert_match(/Unknown realtime broadcast action/, error.message)
  end

  test "broadcast locals name the record after its model" do
    assert_equal({ card: @card }, @card.send(:realtime_broadcast_locals))
  end
end

class RealtimeStreamsGapsTest < ActionView::TestCase
  include RealtimeStreamsHelper

  attr_accessor :current_user

  test "a card belongs to the owner of its pile" do
    owner = users(:one)
    card = owner.piles.first&.cards&.first || begin
      pile = categories(:one).piles.create!(name: "Stream pile", user: owner)
      pile.cards.create!(head: "Stream card", position: 1)
    end
    self.current_user = owner
    assert owned_by_current_user?(card)

    self.current_user = users(:two)
    assert_not owned_by_current_user?(card)
  end

  test "things that are not records are never public streams" do
    assert_not realtime_public?(Object.new)
  end
end

class ApplicationJobSlowTest < ActiveJob::TestCase
  class SlowJob < ApplicationJob
    cattr_accessor :work

    def perform
      work.call
    end
  end

  test "a job that runs longer than 30 seconds is logged as slow" do
    io = StringIO.new
    logger = ActiveSupport::Logger.new(io)
    logger.level = Logger::DEBUG
    Rails.logger.broadcast_to(logger)
    begin
      SlowJob.work = -> { travel 31.seconds }
      SlowJob.perform_now
    ensure
      Rails.logger.stop_broadcasting_to(logger)
      travel_back
    end

    assert_match(/Slow job detected: ApplicationJobSlowTest::SlowJob/, io.string)
  end
end

class ConcernDefaultsTest < ActiveSupport::TestCase
  fixtures :users, :cards

  test "RealtimeBroadcastable default locals expose the record under its model name" do
    card = cards(:one)
    default = RealtimeBroadcastable.instance_method(:realtime_broadcast_locals).bind(card)

    assert_equal({ card: card }, default.call)
  end
end
