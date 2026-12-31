# frozen_string_literal: true

module Arena
  # docs/adr/0056-versions-tried.md
  class KeptYearsController < ApplicationController
    before_action :authenticate_user!

    def create
      kept = current_user.arena_backtests.status_succeeded.where.not(kept_until: nil)
                         .find_by!(token: params.expect(:backtest_token))
      run = BacktestCreationService.call(user: current_user, params: {}, kept_for: kept)
      if run.persisted?
        redirect_to arena_backtest_path(run)
      else
        redirect_to arena_backtest_path(kept, anchor: "kept"), alert: run.errors.full_messages.to_sentence
      end
    end
  end
end
