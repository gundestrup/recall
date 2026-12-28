# Controller for managing category types
# Only administrators may use it.
class CategoryTypesController < ApplicationController
  # CanCanCan authorization - secure by default
  load_and_authorize_resource

  def index
    return if handle_universal_search

    # @category_types already loaded and filtered by CanCanCan
    @pagy, @category_types = pagy(:offset, @category_types.alphabetical, limit: 10)
  end

  def show
    # @category_type already loaded and authorized by CanCanCan
  end

  def new
    # @category_type already loaded as new instance by CanCanCan
  end

  def create
    if @category_type.save
      redirect_to category_types_path, notice: t("flash.category_types.created")
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
    # @category_type already loaded and authorized by CanCanCan
  end

  def update
    if @category_type.update(category_type_params)
      redirect_to category_types_path, notice: t("flash.category_types.updated")
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @category_type.destroy
    redirect_to category_types_path, notice: t("flash.category_types.destroyed")
  end

  def toggle_publish
    @category_type.toggle_published!

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "categorytype_#{@category_type.id}_publish_toggle",
          partial: "shared/publish_toggle",
          locals: { resource: @category_type, url: toggle_publish_category_type_path(@category_type), can_update: true }
        )
      end
      format.html { redirect_to category_types_path, notice: t("flash.category_types.status_updated") }
    end
  end

  private

  def category_type_params
    params.require(:category_type).permit(:name, :published)
  end
end
