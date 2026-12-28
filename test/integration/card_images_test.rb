# frozen_string_literal: true

require "test_helper"

class CardImagesTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @image = Rails.public_path.join("icon.png").binread
  end

  test "a signed-in user can upload an image" do
    sign_in users(:two)
    request_upload

    assert_response :success
    upload = response.parsed_body["direct_upload"]
    put URI(upload["url"]).request_uri, params: @image, headers: upload["headers"]

    assert_response :no_content
    assert_equal @image, ActiveStorage::Blob.last.download
  end

  test "a guest cannot upload" do
    assert_no_difference "ActiveStorage::Blob.count" do
      request_upload
    end

    assert_response :unauthorized
  end

  test "only images can be uploaded" do
    sign_in users(:two)

    %w[application/pdf text/html image/svg+xml image/heic].each do |type|
      assert_no_difference("ActiveStorage::Blob.count", type) { request_upload(content_type: type) }
      assert_response :unprocessable_content
    end
    %w[image/png image/jpeg image/gif image/webp].each do |type|
      request_upload(content_type: type)
      assert_response :success, type
    end
  end

  test "images can be at most 5 MB" do
    sign_in users(:two)

    request_upload(byte_size: 5.megabytes)
    assert_response :success

    [ 5.megabytes + 1, nil ].each do |size|
      assert_no_difference("ActiveStorage::Blob.count") { request_upload(byte_size: size) }
      assert_response :unprocessable_content
    end
  end

  test "a guest sees the resized image" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(@image), filename: "icon.png", content_type: "image/png")

    get rails_representation_path(blob.representation(resize_to_limit: [ 16, 16 ]))
    follow_redirect!

    assert_response :success
    assert_equal "image/png", response.media_type
    assert_equal 16, response.body.b[16, 4].unpack1("N"), "the width in the PNG header"
  end

  test "the inline card form keeps the image when the card cannot be saved" do
    sign_in users(:two)
    category = Category.create!(name: "Image Category", category_type: category_types(:one), published: true)
    pile = category.piles.create!(name: "Image Pile", user: users(:two), published: true)
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(@image), filename: "icon.png", content_type: "image/png")
    front = ActionText::Content.new("").append_attachables(blob).to_html

    post category_pile_cards_path(category, pile), as: :turbo_stream, params: { card_head: "", card_front: front }

    assert_response :success
    editor_value = Nokogiri::HTML5.fragment(response.body).at_css("template").at_css("input[name=card_front]")["value"]
    assert_includes editor_value, "data-trix-attachment"
    assert_includes editor_value, blob.attachable_sgid
  end

  test "unknown pages still get the application's own not found page" do
    get "/no/such/page"

    assert_equal "error404", @controller.action_name
  end

  private

  def request_upload(**changes)
    blob = { filename: "icon.png", byte_size: @image.bytesize, checksum: Digest::MD5.base64digest(@image), content_type: "image/png" }
    post rails_direct_uploads_path, as: :json, params: { blob: blob.merge(changes) }
  end
end
