# frozen_string_literal: true

# Rails lets anyone upload any file. Only signed-in users can write cards, so only they may upload, and only
# images of a reasonable size. The editor gets the same limits from app/views/cards/_editors.html.erb.
Rails.application.config.x.card_images.types = %w[image/png image/jpeg image/gif image/webp].freeze
Rails.application.config.x.card_images.max_size = 5.megabytes

Rails.application.config.to_prepare do
  ActiveStorage::DirectUploadsController.class_eval do
    before_action :authenticate_user!
    before_action :require_small_image

    private

    def require_small_image
      size, type = params.expect(blob: [ :byte_size, :content_type ]).values_at(:byte_size, :content_type)
      limits = Rails.configuration.x.card_images
      allowed = limits.types.include?(type) && size.to_i.between?(1, limits.max_size)

      head :unprocessable_content unless allowed
    end
  end
end
