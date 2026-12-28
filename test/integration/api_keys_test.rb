# frozen_string_literal: true

require "test_helper"

class ApiKeysTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  # Stands for a future API. No such controller or route exists in the app.
  class ProbeController < ActionController::API
    include ApiKeyAuthentication
    before_action :authenticate_api_key!

    def show
      head :ok
    end
  end

  def make_key(name = "Script")
    ApiKey.create!(name: name, user: users(:one))
  end

  def ask(token, verb = :get)
    status = nil
    with_routing do |routes|
      routes.draw { match "probe", to: "api_keys_test/probe#show", via: :all }
      public_send(verb, "/probe", headers: token ? { "Authorization" => "Bearer #{token}" } : {})
      status = response.status
    end
    status
  end

  test "an admin makes a key, sees it once, and only its hash is kept" do
    sign_in users(:one)
    get admin_api_keys_path
    assert_response :success

    assert_difference("ApiKey.count", 1) { post admin_api_keys_path, params: { api_key: { name: "Import script" } } }
    token = css_select("input[readonly]").first["value"]
    key = ApiKey.last

    assert_match(/\Arecall_[\w-]{43}\z/, token)
    assert_equal ApiKey.digest(token), key.token_digest
    assert_not key.attributes.values.include?(token)
    assert_equal users(:one), key.user
    assert_includes response.headers["Cache-Control"], "no-store"

    get admin_api_keys_path
    assert_not_includes response.body, token
    assert_includes response.body, "Import script"
  end

  test "a key needs a name" do
    sign_in users(:one)

    assert_no_difference("ApiKey.count") { post admin_api_keys_path, params: { api_key: { name: "" } } }
    assert_response :unprocessable_content
  end

  test "only admins reach the keys" do
    key = make_key
    [ nil, users(:two) ].each do |user|
      sign_in user if user

      get admin_api_keys_path
      assert_not_equal 200, response.status
      assert_no_difference("ApiKey.count") { post admin_api_keys_path, params: { api_key: { name: "x" } } }
      delete admin_api_key_path(key)
      assert_not key.reload.revoked?
    end
  end

  test "a key reads, and nothing else" do
    key = make_key

    assert_equal 200, ask(key.token)
    assert_not_nil key.reload.last_used_at
    assert_equal 403, ask(key.token, :post)
    assert_equal 403, ask(key.token, :delete)
  end

  test "no key, a wrong one and a revoked one get nothing" do
    key = make_key
    token = key.token

    assert_equal 401, ask(nil)
    assert_equal 401, ask("recall_wrong")

    sign_in users(:one)
    delete admin_api_key_path(key)
    assert key.reload.revoked?
    assert_equal 401, ask(token)
  end

  test "the app itself opens no API" do
    controllers = Rails.root.glob("app/controllers/**/*_controller.rb")

    assert_empty controllers.select { |file| file.read.include?("include ApiKeyAuthentication") }
  end
end
