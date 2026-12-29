# frozen_string_literal: true

# Reviews the signed-in user's due cards from all piles.
class ReviewsController < ApplicationController
  before_action :authenticate_user!

  def show
    @review_queue = ReviewQueue.new(current_user)
  end
end
