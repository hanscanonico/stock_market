# frozen_string_literal: true

class WatchlistEmailsController < ApplicationController
  before_action :authenticate_user!

  # Anything but one of the moves on offer switches the emails off.
  def update
    percent = User::WATCHLIST_MOVES.find { |move| move.to_s == params[:percent] }
    # update_column: the emails must not depend on the rest of the account being valid.
    current_user.update_column(:watchlist_move_percent, percent)
    redirect_back_or_to watchlist_path, notice: notice_for(percent), status: :see_other
  end

  private

  def notice_for(percent)
    percent ? t("watchlist.moves.started", percent: percent) : t("watchlist.moves.stopped")
  end
end
