# frozen_string_literal: true

# Admin users controller for user management operations
class Admin::UsersController < Admin::AdminController
  # Skip parent's load_and_authorize_resource (class: false) to avoid symbol/class conflict
  skip_load_and_authorize_resource
  authorize_resource class: User

  # Sortable index columns: param key -> SQL expression (whitelist; user input never reaches ORDER BY)
  SORTS = {
    "user" => "name",
    "admin_status" => "admin",
    "status" => "confirmed_at",
    "content" => "piles_count + cards_count",
    "last_login" => "last_sign_in_at",
    "created" => "created_at",
  }.freeze

  # GET /admin/users
  def index
    sort_sql = SORTS.fetch(params[:sort].to_s, "email")
    direction = params[:direction] == "desc" ? "DESC" : "ASC"
    @users = User.order(Arel.sql("#{sort_sql} #{direction}"))

    # Apply search filter if provided
    if params[:search].present?
      pattern = "%#{User.sanitize_sql_like(params[:search].to_s.strip)}%"
      users_table = User.arel_table
      # SQLite's LIKE has no escape character unless the query names one.
      @users = @users.where(
        users_table[:email].matches(pattern, "\\").or(users_table[:name].matches(pattern, "\\"))
      )
    end

    @pagy, @users = pagy(:offset, @users, limit: 20)
  end

  def show
    @user = User.friendly.find(params[:id])
    render "admin/admin/user"
  end

  # PATCH /admin/users/:id/toggle_admin
  def toggle_admin
    @user = User.friendly.find(params[:id])
    outcome = @user.with_lock { switch_admin(@user) }
    message = toggle_admin_message(outcome)

    respond_to do |format|
      format.turbo_stream { message.each { |type, text| flash.now[type] = text } }
      format.html { redirect_to admin_users_path, message }
    end
  end

  # PATCH /admin/users/:id
  def update
    @user = User.friendly.find(params[:id])

    if @user.update(user_params)
      redirect_to admin_users_path, notice: t("flash.admin_users.updated", email: @user.email)
    else
      @pagy, @users = pagy(:offset, User.order(:email), limit: 20)
      flash.now[:alert] = t("flash.admin_users.update_failed")
      render :index, status: :unprocessable_content
    end
  end

  # DELETE /admin/users/:id
  def destroy
    @user = User.friendly.find(params[:id])

    # Prevent deletion of the last admin
    if @user.last_admin?
      respond_to do |format|
        format.turbo_stream do
          flash.now[:alert] = t("flash.admin_users.cannot_delete_last")
          render turbo_stream: turbo_stream.update("flash-messages", partial: "shared/flash_messages", locals: { flash: flash })
        end
        format.html { redirect_to admin_users_path, alert: t("flash.admin_users.cannot_delete_last") }
      end
      return
    end

    begin
      @user.destroy

      respond_to do |format|
        format.turbo_stream do
          flash.now[:notice] = t("flash.admin_users.deleted", email: @user.email)
          render turbo_stream: [
            turbo_stream.remove("user_row_#{@user.id}"),
            turbo_stream.update("flash-messages", partial: "shared/flash_messages", locals: { flash: flash }),
          ]
        end
        format.html { redirect_to admin_users_path, notice: t("flash.admin_users.deleted", email: @user.email) }
      end
    rescue => e
      respond_to do |format|
        format.turbo_stream do
          flash.now[:alert] = t("flash.admin_users.delete_failed", message: e.message)
          render turbo_stream: turbo_stream.update("flash-messages", partial: "shared/flash_messages", locals: { flash: flash })
        end
        format.html { redirect_to admin_users_path, alert: t("flash.admin_users.delete_failed", message: e.message) }
      end
    end
  end

  private

  def switch_admin(user)
    return :cannot_remove_last if user.last_admin?

    user.admin? ? revoke_admin(user) : grant_admin(user)
  end

  def revoke_admin(user)
    user.update!(admin: false)
    user.roles.delete(admin_role) if admin_role
    :removed_admin
  end

  def grant_admin(user)
    user.update!(admin: true)
    user.roles << admin_role if admin_role && !user.roles.include?(admin_role)
    :made_admin
  end

  def admin_role
    @admin_role ||= Role.find_by(name: "admin")
  end

  def toggle_admin_message(outcome)
    case outcome
    when :made_admin then { notice: t("flash.admin_users.made_admin", email: @user.email) }
    when :removed_admin then { notice: t("flash.admin_users.removed_admin", email: @user.email) }
    else { alert: t("flash.admin_users.cannot_remove_last") }
    end
  end

  def user_params
    params.require(:user).permit(:email, :name, :title)
  end
end
