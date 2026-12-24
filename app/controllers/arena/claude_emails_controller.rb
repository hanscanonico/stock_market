# frozen_string_literal: true

module Arena
  class ClaudeEmailsController < ApplicationController
    before_action :ask_to_sign_up, only: :new, unless: :user_signed_in?
    before_action :authenticate_user!

    def new = redirect_to(arena_stock_picks_path)

    def create
      unless current_user.claude_emails?
        # update_column: the emails must not depend on the rest of the account being valid.
        current_user.update_column(:claude_emails_through, StockPicksPage.new.traded_on || Date.current)
        Funnel::ActivateService.call(user: current_user, via: "claude_emails")
      end
      redirect_to arena_stock_picks_path, notice: t("arena.claude_emails.started")
    end

    def destroy
      current_user.update_column(:claude_emails_through, nil)
      redirect_back_or_to arena_stock_picks_path, notice: t("arena.claude_emails.stopped"), status: :see_other
    end

    private

    def ask_to_sign_up
      store_location_for(:user, arena_stock_picks_path)
      redirect_to new_user_registration_path, notice: t("arena.claude_emails.signup")
    end
  end
end
