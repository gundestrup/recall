# frozen_string_literal: true

class UserPreferencesController < ApplicationController
  before_action :authenticate_user!

  def update
    @preference = current_user.preference
    authorize! :update, @preference

    if @preference.update(preference_params)
      redirect_to edit_user_registration_path, notice: t("flash.user_preferences.updated")
    else
      redirect_to edit_user_registration_path, alert: @preference.errors.full_messages.to_sentence
    end
  end

  private

  def preference_params
    params.require(:user_preference).permit(:cards_per_session, :fsrs_weights)
  end
end
