# frozen_string_literal: true

module Arena
  class SettingsChecksController < ApplicationController
    before_action :authenticate_user!

    def create
      backtest = current_user.arena_backtests.status_succeeded.find_by!(token: params.expect(:backtest_token))
      if cannot?(:check_settings, backtest)
        redirect_to new_subscription_path, alert: t("gates.arena_settings_check")
      else
        refusal = t("arena.settings_check.refused") unless SettingsCheckStartService.call(backtest: backtest)
        redirect_to arena_backtest_path(backtest, anchor: "numbers"), alert: refusal
      end
    end
  end
end
