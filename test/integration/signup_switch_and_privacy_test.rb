# frozen_string_literal: true

require "test_helper"

class SignupSwitchAndPrivacyTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  NEW_USER = { email: "new@example.com", name: "Nina", title: "stud.med", password: "password1234", password_confirmation: "password1234" }.freeze

  test "sign-up is open until an admin closes it" do
    get new_user_registration_path
    assert_response :success

    sign_in users(:one)
    patch admin_site_setting_path, params: { site_setting: { allow_signups: false } }
    assert_redirected_to admin_root_path
    assert_not SiteSetting.allow_signups?
    sign_out users(:one)

    get new_user_registration_path
    assert_redirected_to new_user_session_path
    assert_no_difference "User.count" do
      post user_registration_path, params: { user: NEW_USER }
    end
    get new_user_session_path
    assert_select "a[href='#{new_user_registration_path}']", count: 0

    sign_in users(:one)
    patch admin_site_setting_path, params: { site_setting: { allow_signups: true } }
    sign_out users(:one)
    assert_difference "User.count", 1 do
      post user_registration_path, params: { user: NEW_USER }
    end
  end

  test "only an admin can change the switch" do
    sign_in users(:two)
    patch admin_site_setting_path, params: { site_setting: { allow_signups: false } }

    assert SiteSetting.allow_signups?
  end

  test "the admin page shows the switch" do
    sign_in users(:one)
    get admin_root_path

    assert_select "form[action*='/admin/site_setting']"
  end

  test "the privacy page is open to all and linked from the footer" do
    get privacy_info_index_path
    assert_response :success
    assert_select "footer a[href='#{privacy_info_index_path}']"
    assert_select "li", text: /31 days/

    get privacy_info_index_path(locale: :da)
    assert_response :success
  end

  test "only old, unconfirmed accounts without piles are deleted" do
    make = lambda do |email, age, confirmed: false|
      User.create!(NEW_USER.merge(email: email)).tap do |user|
        user.update_columns(created_at: age.ago, confirmed_at: confirmed ? Time.current : nil)
      end
    end
    old = make.call("old@example.com", 32.days)
    recent = make.call("recent@example.com", 30.days)
    confirmed = make.call("confirmed@example.com", 400.days, confirmed: true)
    owner = make.call("owner@example.com", 400.days)
    piles(:one).update_columns(user_id: owner.id)

    User.delete_unconfirmed

    assert_not User.exists?(old.id)
    assert_equal 3, User.where(id: [ recent, confirmed, owner ].map(&:id)).count
  end
end
