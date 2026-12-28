# frozen_string_literal: true

class CategoriesController < ApplicationController
  cache_publicly only: %i[index show]

  before_action :set_category, only: [ :show, :edit, :update, :destroy, :toggle_publish ]
  before_action :authorize_category!, only: [ :show, :edit, :update, :destroy, :toggle_publish ]

  def index
    return if params[:search].present? && handle_universal_search

    @pile = Pile.friendly.find(params[:pile_id]) if params[:pile_id].present?
    categories = Category.accessible_by(current_ability).includes(:category_type).alphabetical
    @pagy, @categories = pagy(:offset, categories, limit: 10)

    respond_to do |format|
      format.html
      format.json { render json: @categories.as_json(except: [ :created_at, :updated_at ]) }
    end
  end

  def show
    piles = @category.piles.accessible_by(current_ability).includes(:user, :category).popular_first
    @pagy, @piles = pagy(:offset, piles, limit: 20)

    respond_to do |format|
      format.html
      format.json { render json: category_as_json(@category) }
    end
  end

  def new
    @category = Category.new
    authorize! :create, @category
  end

  def create
    @category = Category.new(category_params)
    authorize! :create, @category

    pile = Pile.friendly.find(params[:pile_id]) if params[:pile_id].present?

    if @category.save
      if pile
        pile.update!(category: @category)
        redirect_to category_pile_path(@category, pile), notice: t("flash.categories.added_to_pile")
      else
        redirect_to categories_path, notice: t("flash.categories.created")
      end
    else
      flash.now[:alert] = t("flash.categories.create_failed")
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @category.update(category_params)
      redirect_to category_path(@category), notice: t("flash.categories.updated")
    else
      flash.now[:alert] = t("flash.categories.update_failed")
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @category.destroy
    redirect_to categories_path, notice: t("flash.categories.deleted")
  end

  def toggle_publish
    @category.toggle_published!

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "category_#{@category.id}_publish_toggle",
          partial: "shared/publish_toggle",
          locals: {
            resource: @category,
            url: toggle_publish_category_path(@category),
            can_update: true,
          }
        )
      end
      format.html { redirect_to category_path(@category), notice: t("flash.categories.status_updated") }
    end
  end

  private

  def set_category
    @category = Category.friendly.find(params[:id])
  end

  def authorize_category!
    action = action_name == "toggle_publish" ? :update : action_name.to_sym
    authorize! action, @category
  end

  # Nested piles and cards are filtered by the visitor's abilities, not read off the associations.
  def category_as_json(category)
    piles = category.piles.accessible_by(current_ability).to_a
    cards = Card.accessible_by(current_ability).where(pile_id: piles.map(&:id)).by_position.group_by(&:pile_id)

    category.as_json(except: [ :created_at, :updated_at ]).merge(
      "piles" => piles.map do |pile|
        pile.as_json(except: [ :user_id, :created_at, :updated_at ]).merge(
          "cards" => cards.fetch(pile.id, []).as_json(except: [ :created_at, :updated_at ])
        )
      end
    )
  end

  def category_params
    params.require(:category).permit(:name, :category_type_id, :published)
  end
end
