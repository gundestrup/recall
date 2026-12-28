# frozen_string_literal: true

# Lets load_resource find a record by its slug as well as by its id.
CanCan::ModelAdapters::ActiveRecordAdapter.define_singleton_method(:find) do |model_class, id|
  (model_class.respond_to?(:friendly) ? model_class.friendly : model_class).find(id)
end
