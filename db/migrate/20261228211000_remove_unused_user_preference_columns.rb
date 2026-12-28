# frozen_string_literal: true

# auto_advance, theme, language and default_interval_days were never read:
# the theme lives in localStorage, the language on users.locale, and FSRS
# computes intervals itself.
class RemoveUnusedUserPreferenceColumns < ActiveRecord::Migration[8.1]
  def change
    remove_check_constraint :user_preferences,
                            name: "default_interval_days_positive",
                            expression: "default_interval_days >= 1"
    remove_column :user_preferences, :auto_advance, :boolean, default: true, null: false
    remove_column :user_preferences, :theme, :string, default: "light", null: false
    remove_column :user_preferences, :language, :string, default: "en", null: false
    remove_column :user_preferences, :default_interval_days, :integer, default: 1, null: false
  end
end
