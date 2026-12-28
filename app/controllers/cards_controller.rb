# frozen_string_literal: true

class CardsController < ApplicationController
  cache_publicly only: %i[index show]

  before_action :set_parents
  before_action :set_card, only: [ :show, :edit, :update, :destroy, :toggle_publish, :move_up, :move_down ]

  def index
    authorize! :read, @pile
    return if params[:search].present? && handle_universal_search

    cards = @pile.cards.accessible_by(current_ability).includes(:rich_text_front, pile: :category).by_position
    @pagy, @cards = pagy(:offset, cards, limit: 20)
  end

  def show
    authorize! :read, @card
  end

  def new
    authorize! :update, @pile
    @card = @pile.cards.build
  end

  def create
    authorize! :update, @pile
    @card = @pile.cards.build(card_params)

    respond_to do |format|
      if @card.save
        format.html { redirect_to category_pile_path(@category, @pile), notice: t("flash.cards.created") }
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.append(@pile.cards_list_id, partial: "cards/card_row", locals: {
              card: @card, show_actions: can?(:update, @pile), can_update: can?(:update, @card)
            }),
            turbo_stream.replace("add-card-target", partial: "piles/add_card_section", locals: { pile: @pile }),
          ]
        end
      else
        format.html { render :new, status: :unprocessable_content }
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(
            "add-card-target",
            partial: "piles/add_card_form",
            locals: { pile: @pile, card: @card }
          )
        end
      end
    end
  end

  def edit
    authorize! :update, @card
  end

  def update
    authorize! :update, @card

    if @card.update(card_params)
      redirect_to category_pile_path(@category, @pile), notice: t("flash.cards.updated")
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    authorize! :destroy, @card
    @card.destroy
    redirect_to category_pile_cards_path(@category, @pile), notice: t("flash.cards.destroyed")
  end

  def move_up
    authorize! :update, @card
    move_relative_to @card.prior_position, :before
  end

  def move_down
    authorize! :update, @card
    move_relative_to @card.subsequent_position, :after
  end

  def toggle_publish
    authorize! :update, @card
    @card.toggle_published!

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "card_#{@card.id}_publish_toggle",
          partial: "shared/publish_toggle",
          locals: {
            resource: @card,
            url: toggle_publish_category_pile_card_path(@category, @pile, @card),
            can_update: true,
          }
        )
      end
      format.html { redirect_to category_pile_card_path(@category, @pile, @card), notice: t("flash.cards.status_updated") }
    end
  end

  private

  # A slug is only unique within its pile, and a page must not show the name of a category the pile isn't in, so
  # every level is looked up inside the one above. /cards/:id has no pile in the address.
  def set_parents
    if params[:pile_id].present?
      @category = Category.friendly.find(params[:category_id])
      @pile = @category.piles.friendly.find(params[:pile_id])
    else
      @card = Card.friendly.find(params[:id])
      @pile = @card.pile
      @category = @pile.category
    end
  end

  def set_card
    @card ||= @pile.cards.friendly.find(params[:id])
  end

  def move_relative_to(relative_card, direction)
    Card.suppressing_turbo_broadcasts do
      @card.update!(position: { direction => relative_card }) if relative_card
    end
    redirect_back fallback_location: category_pile_path(@category, @pile), status: :see_other
  end

  def card_params
    if params[:card].present?
      params.require(:card).permit(:head, :front, :back, :note, :position, :published)
    else
      {
        head: params[:card_head],
        front: params[:card_front],
        back: params[:card_back],
        note: params[:card_note],
        position: params[:card_position],
        published: ActiveModel::Type::Boolean.new.cast(params[:card_published]),
      }.compact
    end
  end
end
