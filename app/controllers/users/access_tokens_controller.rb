# frozen_string_literal: true

module Users
  class AccessTokensController < ApplicationController
    before_action :authenticate_user!

    def index
      no_store
      @page = assistants_page(secret: flash[:access_token])
    end

    def create
      token = current_user.access_tokens.build(params.expect(access_token: [:name]))
      if token.save
        AccountMailer.assistant_connected(current_user, token.name).deliver_later
        flash[:access_token] = token.secret
        redirect_to users_access_tokens_path, status: :see_other
      else
        @page = assistants_page(token: token)
        render :index, status: :unprocessable_content, formats: :html
      end
    end

    def destroy
      token = current_user.access_tokens.find(params.expect(:id))
      token.destroy!
      redirect_to users_access_tokens_path, notice: t("access_tokens.revoked", name: token.name), status: :see_other
    end

    private

    def assistants_page(**) = AssistantsPage.build(user: current_user, **)
  end
end
