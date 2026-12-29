# frozen_string_literal: true

# Fits the 21 FSRS-6 weights to a user's card_reviews history. Replays every
# card's reviews with candidate weights and minimizes the log-loss between the
# predicted retrievability and what actually happened (Again counts as
# forgotten, everything else as remembered) with a Nelder-Mead search.
#
# A fit is only kept when it predicts the history better than the standard
# FSRS-6 defaults, so users without enough or too uniform history keep them.
class FsrsParameterFitter
  # Below this many reviews the fit is too noisy to trust.
  MIN_REVIEWS = 500
  MAX_EVALUATIONS = 500
  # FSRS weights are positive; w[20] is the decay and stays small.
  LOWER_BOUND = 0.001
  UPPER_BOUND = 100.0
  DECAY_UPPER_BOUND = 0.8

  Result = Data.define(:weights, :loss, :default_loss, :scored_reviews)

  def initialize(user, max_evaluations: MAX_EVALUATIONS, min_reviews: MIN_REVIEWS)
    @user = user
    @max_evaluations = max_evaluations
    @min_reviews = min_reviews
  end

  def self.fit!(user, **options)
    new(user, **options).fit!
  end

  # Fits the weights and, when they beat the defaults, saves them to the
  # user's preference. Returns the Result, or nil when the user has too
  # little history or the fit did not improve on the defaults.
  def fit!
    histories = review_histories
    return if histories.sum(&:size) < @min_reviews

    start = Array(@user.preference.fsrs_weights.presence || FsrsScheduler::DEFAULT_WEIGHTS)
    default_loss = loss(start, histories)
    fitted = nelder_mead(start, histories)

    return if fitted[:loss] >= default_loss

    @user.preference.update!(fsrs_weights: fitted[:weights])
    Result.new(weights: fitted[:weights], loss: fitted[:loss], default_loss: default_loss,
               scored_reviews: @scored_reviews)
  end

  private

  # The reviews of every card, oldest first — the unit FSRS replays.
  def review_histories
    @user.card_reviews.order(:card_id, :reviewed_at).to_a.group_by(&:card_id).values
  end

  def loss(weights, histories)
    bounded = bound(weights)
    scheduler = FsrsScheduler.new(weights: bounded)
    total = 0.0
    @scored_reviews = 0
    histories.each do |reviews|
      card_loss, scored = scheduler.replay_loss(reviews)
      total += card_loss
      @scored_reviews += scored
    end
    total
  end

  def bound(weights)
    weights.each_with_index.map do |w, index|
      upper = index == 20 ? DECAY_UPPER_BOUND : UPPER_BOUND
      w.to_f.clamp(LOWER_BOUND, upper)
    end
  end

  # Nelder-Mead over the 21 weights: no gradients needed, a few hundred
  # replays of the history are enough to move the loss down.
  def nelder_mead(start, histories)
    n = start.size
    simplex = [ bound(start) ]
    n.times do |i|
      point = bound(start).dup
      point[i] = (point[i] * 1.05 + LOWER_BOUND).clamp(LOWER_BOUND, i == 20 ? DECAY_UPPER_BOUND : UPPER_BOUND)
      simplex << point
    end
    values = simplex.map { |w| loss(w, histories) }
    evaluations = simplex.size

    while evaluations < @max_evaluations
      order = values.each_index.sort_by { |i| values[i] }
      simplex = order.map { |i| simplex[i] }
      values = order.map { |i| values[i] }
      break if (values.last - values.first).abs < 1e-6

      centroid = Array.new(n) { |j| simplex.first(n).sum { |w| w[j] } / n }
      worst = simplex.last
      reflected = bound(Array.new(n) { |j| centroid[j] + (centroid[j] - worst[j]) })
      reflected_loss = loss(reflected, histories)
      evaluations += 1

      if reflected_loss < values.first
        expanded = bound(Array.new(n) { |j| centroid[j] + 2 * (centroid[j] - worst[j]) })
        expanded_loss = loss(expanded, histories)
        evaluations += 1
        if expanded_loss < reflected_loss
          simplex[-1], values[-1] = expanded, expanded_loss
        else
          simplex[-1], values[-1] = reflected, reflected_loss
        end
      elsif reflected_loss < values[-2]
        simplex[-1], values[-1] = reflected, reflected_loss
      else
        contracted = bound(Array.new(n) { |j| centroid[j] + 0.5 * (centroid[j] - worst[j]) })
        contracted_loss = loss(contracted, histories)
        evaluations += 1
        if contracted_loss < values.last
          simplex[-1], values[-1] = contracted, contracted_loss
        else
          best = simplex.first
          simplex = simplex.map { |w| bound(Array.new(n) { |j| best[j] + 0.5 * (w[j] - best[j]) }) }
          values = simplex.map { |w| loss(w, histories) }
          evaluations += n
        end
      end
    end

    best_index = values.each_index.min_by { |i| values[i] }
    { weights: simplex[best_index], loss: values[best_index] }
  end
end
