# Flash helper for consistent flash message styling and behavior throughout the application
# Provides centralized flash message configuration and rendering utilities
module FlashHelper
  # Flash timeout configuration for different message types
  def flash_timeout(type)
    case type.to_sym
    when :alert, :error then 10000  # Longer for errors
    when :notice then 5000
    when :warning then 7000
    else 5000
    end
  end
end
