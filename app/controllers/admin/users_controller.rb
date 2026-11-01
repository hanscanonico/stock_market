# frozen_string_literal: true

module Admin
  class UsersController < Admin::BaseController
    before_action :set_user, only: [:update, :destroy]

    def index
      @pagy, @users = pagy(User.excluding(current_user).order(created_at: :desc))
      @stats = user_stats
    end

    def update
      if @user.update(user_params)
        render_turbo_update(success: true)
      else
        render_turbo_update(success: false)
      end
    end

    def destroy
      return render_error_toast("flash.admin.user_delete_subscription_active") if @user.stripe_active?

      @user.destroy!
      render turbo_stream: [
        turbo_stream.remove("user_row_#{@user.id}"),
        turbo_stream.replace("admin_users_stats", partial: "admin/users/stats", locals: { stats: user_stats }),
        toast(t("flash.admin.user_deleted", email: @user.email), "success")
      ]
    rescue ActiveRecord::RecordNotDestroyed, ActiveRecord::InvalidForeignKey => e
      Rails.error.report(e, handled: true)
      render_error_toast("flash.admin.user_delete_failed")
    end

    private

    def user_stats
      { total: User.count, pro: User.pro.count, admin: User.admin.count }
    end

    def render_error_toast(key)
      render turbo_stream: toast(t(key, email: @user.email), "error")
    end

    def toast(message, type)
      turbo_stream.append("toast_container", partial: "shared/toast", locals: { message:, type: })
    end

    def set_user
      @user = User.excluding(current_user).find(params[:id])
    end

    def user_params
      params.expect(user: [:plan, :role])
    end

    def render_turbo_update(success:)
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: success ? turbo_stream_success : turbo_stream_failure
        end
      end
    end

    def turbo_stream_success
      [
        turbo_stream.replace(
          "user_row_#{@user.id}",
          partial: "admin/users/user_row",
          locals: { user: @user }
        ),
        turbo_stream.append(
          "toast_container",
          partial: "shared/toast",
          locals: { message: t("flash.admin.user_updated", email: @user.email), type: "success" }
        )
      ]
    end

    def turbo_stream_failure
      turbo_stream.append(
        "toast_container",
        partial: "shared/toast",
        locals: { message: t("flash.admin.user_update_failed"), type: "error" }
      )
    end
  end
end
