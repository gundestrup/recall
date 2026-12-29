# frozen_string_literal: true

# Learning with all piles of a category at once: learn saves the ratings and follows the schedule, practice
# shows every card and saves nothing.
class CategoryLearningController < ApplicationController
  before_action :authenticate_user!, only: :learn
  before_action :set_category

  def learn
    @study_queue = CategoryQueue.new(current_user, @category, limit_new: params[:more_new].blank?)
  end

  # Every seed gives new addresses with the same cards, so search engines are kept out.
  def practice
    response.set_header("X-Robots-Tag", "noindex, nofollow")
    @deck = PracticeDeck.new(current_user, @category, seed: params[:seed].to_s, page: params[:page].to_s)
  end

  private

  def set_category
    @category = Category.friendly.find(params[:id])
    authorize! :read, @category
  end
end
