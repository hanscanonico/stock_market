# frozen_string_literal: true

module Admin
  class UsersController < Admin::BaseController
    before_action :set_user, only: [:update]

    def index
      @pagy, @users = pagy(User.where.not(id: current_user.id).order(created_at: :desc))
      @total_users = User.count
      @pro_users = User.where(plan: :pro).count
      @admin_users = User.where(role: :admin).count
    end

    def update
      if @user.update(user_params)
        render_turbo_update(success: true)
      else
        render_turbo_update(success: false)
      end
    end

    private

    def set_user
      @user = User.where.not(id: current_user.id).find(params[:id])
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
