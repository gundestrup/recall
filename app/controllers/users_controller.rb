class UsersController < ApplicationController
  # An account has a public page only when its email address is confirmed, so a false sign-up shows nothing to anyone.
  def show
    @user = User.confirmed.friendly.find(params[:id])
  end
end
