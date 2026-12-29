# frozen_string_literal: true

class ApplicationController < ActionController::Base
  # Changes to the importmap invalidate cached HTML responses.
  stale_when_importmap_changes

  include Pagy::Method
  include PublicCaching
  include RateLimited
  include LocaleSwitching

  throttle to: 300, within: 5.minutes, name: "requests/ip"

  before_action :configure_permitted_parameters, if: :devise_controller?

  protect_from_forgery with: :exception

  rescue_from CanCan::AccessDenied do |exception|
    stop_visitor_caching
    respond_to do |format|
      format.json { render json: { error: exception.message }, status: :forbidden }
      format.html do
        if user_signed_in?
          redirect_to root_path, alert: exception.message
        else
          redirect_to new_user_session_path, alert: exception.message
        end
      end
    end
  end

  rescue_from ActiveRecord::RecordNotFound do
    stop_visitor_caching
    render_not_found
  end

  def default_url_options
    { locale: locale_param_for_url }.compact
  end

  private

  # Only an explicit ?locale= sticks to generated links, so a guest's choice survives the next click.
  # A language that comes from the signed-in user's saved preference or from Accept-Language applies
  # to every request on its own; adding it to URLs would re-save it as an explicit choice (undoing
  # a switch back to "Automatic") and would bake the browser's language into links.
  def locale_param_for_url
    return nil if params[:locale].blank? || params[:locale] == LocaleSwitching::BROWSER

    params[:locale].to_s == I18n.locale.to_s ? I18n.locale.to_sym : nil
  end

  # rescue_from runs after the locale has been put back, so the page sets it again.
  def render_not_found
    @missing_path = params[:path].presence || request.fullpath

    I18n.with_locale(@request_locale || I18n.locale) do
      respond_to do |format|
        format.html { render "info/error404", status: :not_found }
        format.json { render json: { error: "Record not found" }, status: :not_found }
        format.any { head :not_found }
      end
    end
  end

  # /cards/12 and /piles/12 come from links to the old site, so a number is an id here, also when another record has
  # that number as its slug.
  def find_by_old_address(model)
    id = params[:id].to_s
    (model.find_by(id: id) if id.match?(/\A\d+\z/)) || model.friendly.find(id)
  end

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_in, keys: [ :otp_attempt ])
    devise_parameter_sanitizer.permit(:sign_up, keys: [ :name, :title ])
    devise_parameter_sanitizer.permit(:account_update, keys: [ :name, :title, :locale ])
  end

  def handle_universal_search
    return false if params[:search].blank?

    load_search_results
    render "search/index"
    true
  end

  def load_search_results
    @search_service = SearchService.new(
      query: params[:search],
      sort: params[:sort].presence || "created_at_desc",
      user: current_user
    )
    results = @search_service.results

    @categories = results[:categories]
    @piles = results[:piles]
    @cards = results[:cards]
    @search_results_count = results[:total_count]
    @search_results_limited = results[:limited]
    @search_empty_state = results[:empty_state]
    @browse_categories = Category.accessible_by(current_ability).alphabetical.limit(12) if @search_empty_state
  end
end
