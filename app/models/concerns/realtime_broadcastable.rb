# Shared after-commit Turbo broadcasting for records shown in realtime lists.
module RealtimeBroadcastable
  extend ActiveSupport::Concern

  included do
    include Turbo::Broadcastable

    after_create_commit :broadcast_realtime_create
    after_update_commit :broadcast_realtime_update
    after_destroy_commit :broadcast_realtime_destroy
  end

  private

  def broadcast_realtime_create
    broadcast_realtime_operations(:create)
  end

  def broadcast_realtime_update
    broadcast_realtime_operations(:update)
  end

  def broadcast_realtime_destroy
    broadcast_realtime_operations(:destroy)
  end

  def broadcast_realtime_operations(event)
    realtime_broadcast_operations(event).each { |operation| broadcast_realtime_operation(operation) }
  end

  def broadcast_realtime_operation(operation)
    stream = operation.fetch(:stream)
    locals = realtime_broadcast_locals.merge(operation.fetch(:locals, {}))

    case operation.fetch(:action)
    when :append
      broadcast_append_later_to stream, target: realtime_broadcast_target,
        partial: realtime_broadcast_partial, locals: locals
    when :replace
      broadcast_replace_later_to stream,
        partial: realtime_broadcast_partial, locals: locals
    when :remove
      broadcast_remove_to stream
    else
      raise ArgumentError, "Unknown realtime broadcast action: #{operation[:action].inspect}"
    end
  end

  def realtime_public_stream_action(event, was_public: public?)
    is_public = public?

    case event
    when :create
      :append if is_public
    when :update
      return :append if is_public && !was_public
      return :remove if was_public && !is_public

      :replace if is_public
    when :destroy
      :remove if was_public
    end
  end

  def realtime_broadcast_locals
    { model_name.element.to_sym => self }
  end
end
