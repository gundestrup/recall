# Helpers for the authorized Turbo stream subscriptions used by realtime views.
module RealtimeStreamsHelper
  STREAMABLE_CLASSES = [ Category, CategoryType, Pile, Card ].freeze
  PUBLIC_STREAMABLE_CLASSES = [ Category, Pile, Card ].freeze

  def realtime_streams_for(resource)
    resources = [ resource ]
    resources << Card if resource.is_a?(Pile) && realtime_public?(resource) && !owned_by_current_user?(resource)

    streams = resources.flat_map { |page_resource| realtime_streams_for_resource(page_resource) }
    if resource.is_a?(Pile) && user_signed_in?
      if realtime_admin?
        streams << [ :admin, :cards ]
      elsif can?(:manage, resource) || (!realtime_public?(resource) && can?(:read, resource))
        streams << [ current_user, :cards ]
      end
    end
    streams.uniq
  end

  def realtime_streams(resource)
    safe_join(realtime_streams_for(resource).map { |stream| turbo_stream_from(stream) })
  end

  private

  def realtime_streams_for_resource(resource)
    klass = resource.is_a?(Class) ? resource : resource.class
    return [] unless STREAMABLE_CLASSES.include?(klass)

    streams = []
    if realtime_admin?
      streams << [ :admin, stream_name_for(klass) ]
    elsif resource.is_a?(Class)
      streams << [ :public, stream_name_for(klass) ] if PUBLIC_STREAMABLE_CLASSES.include?(klass)
    elsif realtime_public?(resource) && !owned_by_current_user?(resource)
      # Owners follow their own stream instead: the public one removes a card when it is unpublished.
      streams << [ :public, stream_name_for(klass) ]
    end

    if !resource.is_a?(Class) && owned_by_current_user?(resource)
      streams << [ current_user, stream_name_for(klass) ]
    end

    streams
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
