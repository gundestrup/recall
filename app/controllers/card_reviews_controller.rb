# frozen_string_literal: true

# Saves how well a signed-in user remembered a card, then shows the next one.
class CardReviewsController < ApplicationController
  before_action :authenticate_user!

  def create
    pile = Pile.friendly.find(params[:pile_id])
    authorize! :learn, pile
    card = pile.cards.published.friendly.find(params[:card_id])
    rating = UserLearning::RATINGS[params[:rating]]
    return head :unprocessable_content unless rating

    UserLearning.record_review!(user: current_user, card: card, rating: rating, times_studied: params[:times_studied].to_s.to_i)
    redirect_to next_card_path(pile), status: :see_other
  end

  private

  # Back to where the card was shown: the pile, its category, or the review across piles.
  def next_card_path(pile)
    more_new = params[:more_new].presence

    case params[:return_to]
    when "review" then review_path
    when "category" then learn_category_path(pile.category, more_new: more_new)
    else learn_category_pile_path(pile.category, pile, more_new: more_new)
    end
  end
end
