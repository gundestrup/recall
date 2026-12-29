# frozen_string_literal: true

class PilesController < ApplicationController
  MAX_IMPORT_BYTES = 5.megabytes
  RENAMED_CARDS_SHOWN = 5

  cache_publicly only: %i[index show]

  before_action :set_category
  before_action :set_pile, only: [
    :show, :edit, :update, :destroy, :learn, :sort, :toggle_publish,
    :csv_import, :csv_export, :xml_import, :xml_export, :json_import, :json_export,
    :show_add_card_form, :show_add_card_section
  ]

  def index
    authorize! :read, @category
    return if params[:search].present? && handle_universal_search

    piles = Pile.accessible_by(current_ability).where(category: @category).includes(:user, :category).popular_first
    @pagy, @piles = pagy(:offset, piles, limit: 10)
  end

  def show
    authorize! :read, @pile
    # /piles/:id has no category, and the page needs one.
    return redirect_to category_pile_path(@pile.category, @pile), status: :moved_permanently if !@category && request.format.html?

    visible_cards = load_visible_cards

    respond_to do |format|
      format.html
      format.json { render json: pile_with_visible_cards(visible_cards).as_json(include: [ :cards, :category ], except: [ :user_id ]) }
      format.xml { render xml: pile_with_visible_cards(visible_cards).as_json(include: [ :cards, :category ], except: [ :user_id ]).to_xml(root: "pile") }
    end
  end

  def learn
    authorize! :learn, @pile
    @pile.increment!(:popularity)

    # Signed-in users study what is due. A page number means browsing the cards in order, which guests always do.
    if user_signed_in? && params[:page].blank?
      @study_queue = StudyQueue.new(current_user, @pile.cards.published, limit_new: params[:more_new].blank?)
      return render :study unless @study_queue.empty?
    end

    @pagy, @cards = pagy(:offset, @pile.cards.published.by_position, limit: 1)
  end

  def new
    @pile = @category.piles.build
    authorize! :create, @pile
  end

  def create
    @pile = @category.piles.build(pile_params)
    @pile.user = current_user
    authorize! :create, @pile

    if @pile.save
      redirect_to category_pile_path(@category, @pile), notice: t("flash.piles.created")
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
    authorize! :update, @pile
  end

  def update
    authorize! :update, @pile

    if @pile.update(pile_params)
      redirect_to category_pile_path(@category, @pile), notice: t("flash.piles.updated")
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    authorize! :destroy, @pile
    @pile.destroy
    redirect_to category_piles_path(@category), notice: t("flash.piles.destroyed")
  end

  def sort
    authorize! :update, @pile

    sort_cards(Array(params[:cardlist]))

    render json: { status: "success" }
  end

  def toggle_publish
    authorize! :update, @pile
    @pile.toggle_published!

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "pile_#{@pile.id}_publish_toggle",
          partial: "shared/publish_toggle",
          locals: {
            resource: @pile,
            url: toggle_publish_category_pile_path(@category, @pile),
            can_update: true,
          }
        )
      end
      format.html { redirect_to category_pile_path(@category, @pile), notice: t("flash.piles.status_updated") }
    end
  end

  def csv_import
    import_cards(CsvImportService)
  end

  def json_import
    import_cards(JsonImportService)
  end

  def xml_import
    import_cards(XmlImportService)
  end

  def csv_export
    export_pile(CsvExportService, "text/csv", "csv")
  end

  def json_export
    export_pile(JsonExportService, "application/json", "json")
  end

  def xml_export
    export_pile(XmlExportService, "application/xml", "xml")
  end

  def show_add_card_form
    authorize! :update, @pile
    respond_to(&:turbo_stream)
  end

  def show_add_card_section
    authorize! :update, @pile
    respond_to(&:turbo_stream)
  end

  private

  def set_category
    @category = Category.friendly.find(params[:category_id]) if params[:category_id].present?
  end

  # Looked up inside the category in the address. /piles/:id has none.
  def set_pile
    @pile = @category ? @category.piles.friendly.find(params[:id]) : find_by_old_address(Pile)
    @category ||= @pile.category
  end

  # Serialization reads the association, so load it with only the cards this visitor may see.
  def pile_with_visible_cards(cards)
    @pile.association(:cards).target = cards.to_a
    @pile
  end

  # The browser sends the visible cards in their new order. Those cards exchange the positions
  # they already occupy, so sorting one page never moves cards on another page. Position changes
  # cannot be shown by replacing one row, so these updates do not broadcast rows.
  def sort_cards(cardlist)
    ordered_ids = cardlist.filter_map { |id| Integer(id, exception: false) }.uniq
    return if ordered_ids.empty?

    Card.suppressing_turbo_broadcasts do
      @pile.with_lock do
        current_order = @pile.cards.by_position.pluck(:id)
        ids_in_current_order = current_order.to_h { |id| [ id, true ] }
        ids_in_pile = ordered_ids.select { |id| ids_in_current_order.key?(id) }

        if ids_in_pile.any?
          ids_being_sorted = ids_in_pile.to_h { |id| [ id, true ] }
          sorted_slots = current_order.each_index.select { |index| ids_being_sorted.key?(current_order[index]) }
          target_order = current_order.dup
          sorted_slots.each_with_index do |slot, index|
            target_order[slot] = ids_in_pile[index]
          end

          cards_by_id = @pile.cards.index_by(&:id)
          target_order.each_with_index do |wanted_id, target_index|
            current_index = current_order.index(wanted_id)
            next if current_index == target_index

            cards_by_id.fetch(wanted_id).update!(position: { before: current_order[target_index] })
            current_order.delete_at(current_index)
            current_order.insert(target_index, wanted_id)
          end
        end
      end
    end
  end

  def pile_params
    params.require(:pile).permit(:name, :description, :published)
  end

  def import_cards(service)
    authorize! :import, @pile

    file = params.dig(:dump, :file)
    unless file.respond_to?(:read)
      flash.now[:alert] = t("flash.piles.no_file")
      return render_failed_import
    end
    if file.size > MAX_IMPORT_BYTES
      flash.now[:alert] = t("flash.piles.file_too_large", limit: helpers.number_to_human_size(MAX_IMPORT_BYTES))
      return render_failed_import
    end

    result = service.import_cards(file.read, @pile, current_user)
    if result[:success]
      flash[:notice] = import_success_message(result)
      redirect_to category_pile_path(@category, @pile)
    else
      flash.now[:alert] = result[:error] || t("flash.piles.import_failed")
      render_failed_import
    end
  rescue CanCan::AccessDenied
    redirect_to category_pile_path(@category, @pile),
      alert: t("flash.piles.import_permission")
  rescue CSV::MalformedCSVError => e
    flash.now[:alert] = t("flash.piles.invalid_csv", message: e.message)
    render_failed_import
  rescue => e
    flash.now[:alert] = t("flash.piles.import_failed_with_message", message: e.message)
    render_failed_import
  end

  # The page links must lead to the pile's page, also when it is shown after a failed import.
  def load_visible_cards
    visible_cards = @pile.cards.accessible_by(current_ability).includes(:rich_text_front, pile: :category).by_position
    @pagy, @cards = pagy(:offset, visible_cards, limit: 25, path: category_pile_path(@category, @pile))
    visible_cards
  end

  def render_failed_import
    load_visible_cards
    render "show", status: :unprocessable_content
  end

  def import_success_message(result)
    parts = [ t("flash.piles.import_success", count: result[:imported_count]) ]
    parts << t("flash.piles.import_skipped", count: result[:skipped_count]) if result[:skipped_count].to_i.positive?
    parts << t("flash.piles.import_renamed", count: result[:renamed_count]) if result[:renamed_count].to_i.positive?
    parts << renamed_cards_text(result[:renamed_cards]) if result[:renamed_cards].present?
    parts.join(" ")
  end

  # Only the first new names: the message is kept in the session cookie, which holds 4 KB.
  def renamed_cards_text(cards)
    names = cards.first(RENAMED_CARDS_SHOWN).map { |card| card[:new].truncate(60) }
    names << "…" if cards.size > RENAMED_CARDS_SHOWN
    t("flash.piles.renamed_cards", names: names.join(", "))
  end

  def export_pile(service, content_type, extension)
    authorize! :export, @pile

    cards = current_user&.owns?(@pile) ? @pile.cards : @pile.cards.published
    data = service.export_pile(@pile, cards.with_all_rich_text)
    filename = "#{@pile.category.name.parameterize}-#{@pile.name.parameterize}.#{extension}"
    send_data data, type: content_type, filename: filename, disposition: "attachment"
  rescue CanCan::AccessDenied
    redirect_to category_pile_path(@category, @pile), alert: t("flash.piles.export_denied")
  rescue => e
    redirect_to category_pile_path(@category, @pile), alert: t("flash.piles.export_failed", message: e.message)
  end
end
