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
      return respond_with_deletion_error("flash.admin.user_delete_subscription_active") if @user.stripe_active?
      return respond_with_deletion_error("flash.admin.user_delete_failed") unless destroy_user

      respond_with_deletion
    end

    private

    def destroy_user
      @user.destroy!
    rescue ActiveRecord::ActiveRecordError => e
      Sentry.capture_exception(e, extra: { user_id: @user.id })
      false
    end

    def respond_with_deletion
      message = t("flash.admin.user_deleted", email: @user.email)
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.remove("user_row_#{@user.id}"),
            refreshed_stats,
            toast(message, "success")
          ]
        end
        format.html { redirect_to admin_users_path, notice: message }
      end
    end

    def respond_with_deletion_error(key)
      message = t(key, email: @user.email)
      respond_to do |format|
        format.turbo_stream { render turbo_stream: toast(message, "error") }
        format.html { redirect_to admin_users_path, alert: message }
      end
    end

    def user_stats
      { total: User.count, pro: User.pro.count, admin: User.admin.count }
    end

    def refreshed_stats
      turbo_stream.replace("admin_users_stats", partial: "admin/users/stats", locals: { stats: user_stats })
    end

    def toast(message, type)
      turbo_stream.append("toast_container", partial: "shared/toast", locals: { message:, type: })
    end

    def set_user
      @user = User.excluding(current_user).find(params.expect(:id))
    end

    def user_params
      params.expect(user: %i[plan role internal])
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
        turbo_stream.replace("user_row_#{@user.id}", partial: "admin/users/user_row", locals: { user: @user }),
        refreshed_stats,
        toast(t("flash.admin.user_updated", email: @user.email), "success")
      ]
    end

    def turbo_stream_failure
      toast(t("flash.admin.user_update_failed"), "error")
    end
  end
end
