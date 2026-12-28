# Concern for models that can be owned by users
module Ownable
  extend ActiveSupport::Concern

  included do
    belongs_to :user
  end
end
