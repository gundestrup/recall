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
    case operation.fetch(:action)
    when :append, :replace
      broadcast_realtime_row(operation)
    when :remove
      broadcast_remove_to operation.fetch(:stream)
    else
      raise ArgumentError, "Unknown realtime broadcast action: #{operation[:action].inspect}"
    end
  end

  # Appends the row to the list, or replaces the one that is there.
  def broadcast_realtime_row(operation)
    stream = operation.fetch(:stream)
    row = {
      partial: realtime_broadcast_partial,
      locals: realtime_broadcast_locals.merge(operation.fetch(:locals, {})),
    }
    return broadcast_replace_later_to(stream, **row) if operation[:action] == :replace

    broadcast_append_later_to(stream, target: realtime_broadcast_target, **row)
  end

  def realtime_public_stream_action(event, was_public: public?)
    case event
    when :create then (:append if public?)
    when :update then realtime_public_update_action(was_public)
    when :destroy then (:remove if was_public)
    end
  end

  # A record that becomes public joins the public list, and one that stops being public leaves it.
  def realtime_public_update_action(was_public)
    return (:remove if was_public) unless public?

    was_public ? :replace : :append
  end

  def realtime_broadcast_locals
    { model_name.element.to_sym => self }
  end
end
