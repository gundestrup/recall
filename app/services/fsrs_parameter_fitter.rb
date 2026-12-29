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
    simplex = initial_simplex(start)
    values = simplex.map { |w| loss(w, histories) }
    evaluations = simplex.size

    while evaluations < @max_evaluations
      simplex, values = sort_by_loss(simplex, values)
      break if (values.last - values.first).abs < 1e-6

      evaluations += improve_simplex(simplex, values, histories)
    end

    best_index = values.each_index.min_by { |i| values[i] }
    { weights: simplex[best_index], loss: values[best_index] }
  end

  # The start and, for every weight, a point with only that weight nudged.
  def initial_simplex(start)
    origin = bound(start)
    nudged = origin.each_index.map do |i|
      point = origin.dup
      point[i] = point[i] * 1.05 + LOWER_BOUND
      bound(point)
    end
    [ origin, *nudged ]
  end

  def sort_by_loss(simplex, values)
    order = values.each_index.sort_by { |i| values[i] }
    [ order.map { |i| simplex[i] }, order.map { |i| values[i] } ]
  end

  # One step on a simplex sorted by loss, changed in place. Returns the number of evaluations to count.
  def improve_simplex(simplex, values, histories)
    centroid = centroid_of(simplex)
    worst = simplex.last
    reflected = away_from(worst, centroid, 1)
    reflected_loss = loss(reflected, histories)

    if reflected_loss < values.first
      expanded = away_from(worst, centroid, 2)
      expanded_loss = loss(expanded, histories)
      if expanded_loss < reflected_loss
        simplex[-1], values[-1] = expanded, expanded_loss
      else
        simplex[-1], values[-1] = reflected, reflected_loss
      end
      2
    elsif reflected_loss < values[-2]
      simplex[-1], values[-1] = reflected, reflected_loss
      1
    else
      1 + contract_or_shrink(simplex, values, centroid, histories)
    end
  end

  def contract_or_shrink(simplex, values, centroid, histories)
    contracted = away_from(simplex.last, centroid, 0.5)
    contracted_loss = loss(contracted, histories)

    if contracted_loss < values.last
      simplex[-1], values[-1] = contracted, contracted_loss
      return 1
    end

    shrink(simplex, values, histories)
    1 + centroid.size
  end

  def shrink(simplex, values, histories)
    best = simplex.first
    simplex.map! { |w| bound(Array.new(best.size) { |j| best[j] + 0.5 * (w[j] - best[j]) }) }
    values.replace(simplex.map { |w| loss(w, histories) })
  end

  # The mean of all points but the worst.
  def centroid_of(simplex)
    n = simplex.size - 1
    Array.new(n) { |j| simplex.first(n).sum { |w| w[j] } / n }
  end

  # The point on the far side of the centroid from the worst one.
  def away_from(worst, centroid, factor)
    bound(Array.new(centroid.size) { |j| centroid[j] + factor * (centroid[j] - worst[j]) })
  end
end
