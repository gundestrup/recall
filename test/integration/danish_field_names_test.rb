# frozen_string_literal: true

require "test_helper"

# Error messages start with the name of the field. Without a Danish name, Rails makes one from the English column name.
class DanishFieldNamesTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  FORM_MODELS = [ Card, Pile, Category, CategoryType, User ].freeze
  # Devise adds errors to these fields without a validator that names them.
  DEVISE_FIELDS = %i[password_confirmation current_password reset_password_token].freeze

  test "every field that can have an error has a Danish name" do
    missing = FORM_MODELS.flat_map do |model|
      fields_with_errors(model).filter_map do |field|
        key = "activerecord.attributes.#{model.model_name.i18n_key}.#{field}"
        key unless I18n.exists?(key, :da, fallback: false)
      end
    end

    assert_empty missing, "Add these to config/locales/da.yml"
  end

  test "the English names are the ones Rails makes" do
    I18n.with_locale(:en) do
      FORM_MODELS.each do |model|
        fields_with_errors(model).excluding(DEVISE_FIELDS, :friendly_id).each do |field|
          assert_equal field.to_s.humanize, model.human_attribute_name(field), "#{model}##{field}"
        end
      end
    end
  end

  # The slug has no field of its own in the forms, so its errors carry the name of the field it is made from.
  test "a reserved word is refused with the name of the field in both languages" do
    FORM_MODELS.each do |model|
      source = model.friendly_id_config.base
      record = model.new(source => "New")

      %i[en da].each do |locale|
        I18n.with_locale(locale) do
          record.valid?
          expected = "#{model.human_attribute_name(source)} #{I18n.t("errors.messages.exclusion")}"
          assert_equal [ expected ], record.errors.full_messages_for(:friendly_id), "#{model} in #{locale}"
        end
      end
    end
  end

  test "the card form names its fields in Danish" do
    sign_in users(:two)

    assert_form_errors "Overskrift skal udfyldes", "Note er for lang (højst 2000 tegn)" do
      post category_pile_cards_path(categories(:one), piles(:four), locale: :da), params: { card: { head: "", note: "x" * 2001 } }
    end
  end

  test "the card form refuses a reserved word in both languages" do
    sign_in users(:two)

    { da: "Overskrift er reserveret", en: "Head is reserved" }.each do |locale, message|
      assert_form_errors message do
        post category_pile_cards_path(categories(:one), piles(:four), locale: locale), params: { card: { head: "New", front: "Q" } }
      end
    end
  end

  test "the pile form names its fields in Danish" do
    sign_in users(:two)

    assert_form_errors "Navn skal udfyldes", "Beskrivelse er for lang (højst 2000 tegn)" do
      post category_piles_path(categories(:one), locale: :da), params: { pile: { name: "", description: "x" * 2001 } }
    end
  end

  test "the category form names its fields in Danish" do
    sign_in users(:one)

    assert_form_errors "Kategoritype skal udfyldes", "Navn skal udfyldes" do
      post categories_path(locale: :da), params: { category: { name: "", category_type_id: "" } }
    end
  end

  test "the category type form names its fields in Danish" do
    sign_in users(:one)

    assert_form_errors "Navn skal udfyldes" do
      post category_types_path(locale: :da), params: { category_type: { name: "" } }
    end
    assert_select "label[for=category_type_name]", text: "Navn"
  end

  test "the sign-up form names its fields in Danish" do
    assert_form_errors "E-mail skal udfyldes", "Adgangskode skal udfyldes", "Navn skal udfyldes", "Titel skal udfyldes" do
      post user_registration_path(locale: :da), params: { user: { email: "", name: "", title: "", password: "" } }
    end
    assert_select "label[for=user_name]", text: "Navn"
    assert_select "label[for=user_title]", text: "Titel"
  end

  private

  def fields_with_errors(model)
    fields = model.validators.flat_map(&:attributes).uniq
    model == User ? fields | DEVISE_FIELDS : fields
  end

  def assert_form_errors(*messages)
    yield

    assert_response :unprocessable_content
    assert_equal messages.sort, css_select(".notification.is-danger li").map { |item| item.text.strip }.sort
  end
end
