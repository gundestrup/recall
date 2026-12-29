# Helpers for the authorized Turbo stream subscriptions used by realtime views.
module RealtimeStreamsHelper
  STREAMABLE_CLASSES = [ Category, CategoryType, Pile, Card ].freeze
  PUBLIC_STREAMABLE_CLASSES = [ Category, Pile, Card ].freeze

  def realtime_streams_for(resource)
    resources = [ resource ]
    resources << Card if follows_public_cards?(resource)

    streams = resources.flat_map { |page_resource| realtime_streams_for_resource(page_resource) }
    streams << pile_cards_stream(resource) if resource.is_a?(Pile)
    streams.compact.uniq
  end

  def realtime_streams(resource)
    safe_join(realtime_streams_for(resource).map { |stream| turbo_stream_from(stream) })
  end

  private

  def follows_public_cards?(resource)
    resource.is_a?(Pile) && realtime_public?(resource) && !owned_by_current_user?(resource)
  end

  # The cards of a pile that only some users may see.
  def pile_cards_stream(pile)
    return unless user_signed_in?
    return [ :admin, :cards ] if realtime_admin?

    [ current_user, :cards ] if can?(:manage, pile) || (!realtime_public?(pile) && can?(:read, pile))
  end

  def realtime_streams_for_resource(resource)
    klass = resource.is_a?(Class) ? resource : resource.class
    return [] unless STREAMABLE_CLASSES.include?(klass)

    streams = [ shared_stream(resource, klass) ]
    streams << [ current_user, stream_name_for(klass) ] if !resource.is_a?(Class) && owned_by_current_user?(resource)
    streams.compact
  end

  def shared_stream(resource, klass)
    return [ :admin, stream_name_for(klass) ] if realtime_admin?

    [ :public, stream_name_for(klass) ] if follows_public_stream?(resource, klass)
  end

  def follows_public_stream?(resource, klass)
    return PUBLIC_STREAMABLE_CLASSES.include?(klass) if resource.is_a?(Class)

    # Owners follow their own stream instead: the public one removes a card when it is unpublished.
    realtime_public?(resource) && !owned_by_current_user?(resource)
  end

  # Admin streams carry everyone's drafts. can?(:manage, Pile) would not do here: asked about a class,
  # CanCanCan answers true for any user who can manage at least some piles.
  def realtime_admin?
    user_signed_in? && can?(:access, :admin)
  end

  def owned_by_current_user?(resource)
    return false if current_user.nil?

    owner_id = case resource
    when Pile then resource.user_id
    when Card then resource.owner&.id
    end

    owner_id == current_user.id
  end

  def stream_name_for(klass)
    klass.name.underscore.pluralize.to_sym
  end

  def realtime_public?(resource)
    case resource
    when Category, Pile, Card
      resource.public?
    else
      false
    end
  end
end
