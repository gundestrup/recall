# frozen_string_literal: true

require "test_helper"

class ImportOrderTest < ActiveSupport::TestCase
  HEADS = %w[First Second Third].freeze

  setup do
    category = Category.create!(name: "Order category", category_type: category_types(:one), published: true)
    @user = users(:two)
    @pile = category.piles.create!(name: "Order pile", user: @user, published: true)
    @pile.cards.create!(head: "Already here", front: "q")
  end

  test "JSON import keeps the order of the file, after existing cards" do
    assert_import JsonImportService, { cards: HEADS.map { |head| { head: head, front: "q" } } }.to_json
  end

  test "XML import keeps the order of the file, after existing cards" do
    cards = HEADS.map { |head| "<card><head>#{head}</head><front>q</front></card>" }.join
    assert_import XmlImportService, "<pile><cards>#{cards}</cards></pile>"
  end

  test "CSV import keeps the order of the file, after existing cards" do
    assert_import CsvImportService, "head,front\n#{HEADS.map { |head| "#{head},q\n" }.join}"
  end

  private

  def assert_import(service, content)
    assert service.import_cards(content, @pile, @user)[:success]
    assert_equal [ "Already here", *HEADS ], @pile.cards.by_position.pluck(:head)
    assert_equal [ 1, 2, 3, 4 ], @pile.cards.by_position.pluck(:position)
  end
end
