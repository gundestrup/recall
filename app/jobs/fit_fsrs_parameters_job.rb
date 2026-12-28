# frozen_string_literal: true

# Refits the FSRS-6 weights of every user with enough review history
# (FsrsParameterFitter::MIN_REVIEWS). Runs weekly; a fit is only saved when
# it predicts the user's history better than the standard weights.
class FitFsrsParametersJob < ApplicationJob
  def perform
    eligible_users.find_each do |user|
      result = FsrsParameterFitter.fit!(user)
      if result
        Rails.logger.info "[FitFsrsParametersJob] user=#{user.id} loss=#{result.loss.round(4)} " \
                          "default=#{result.default_loss.round(4)} samples=#{result.scored_reviews}"
      end
    rescue => e
      Rails.logger.error "[FitFsrsParametersJob] user=#{user.id} failed: #{e.message}"
    end
  end

  private

  def eligible_users
    User.where(id: CardReview.group(:user_id)
                             .having("COUNT(*) >= ?", FsrsParameterFitter::MIN_REVIEWS)
                             .select(:user_id))
  end
end
