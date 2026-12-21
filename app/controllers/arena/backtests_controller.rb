# frozen_string_literal: true

module Arena
  # A result page is public to whoever holds its token; listing and running backtests need an account.
  class BacktestsController < ApplicationController
    before_action :authenticate_user!, except: :show

    def index
      @pagy, @backtests = pagy(current_user.arena_backtests.without_series.order(created_at: :desc))
    end

    def show
      @page = Arena::BacktestPage.build(
        token: params[:token], viewer: current_user, ability: current_ability,
        paginate: ->(scope) { pagy(scope, limit: Arena::BacktestPage::ROUNDS_PER_PAGE) }
      )
    end

    def new
      @form = Arena::BacktestForm.build(params: prefill_params, viewer: current_user)
    end

    def create
      backtest = Arena::BacktestCreationService.call(user: current_user, params: form_params)

      if backtest.persisted?
        notice = t("arena.backtests.flash.reopened") unless backtest.previously_new_record?
        redirect_to arena_backtest_path(backtest), notice: notice
      else
        @form = Arena::BacktestForm.build(params: form_params, viewer: current_user, backtest: backtest)
        render :new, status: :unprocessable_content
      end
    end

    private

    def prefill_params
      params.permit(:agent, :template, :strategy_key, :horizon, :starts_on, :ends_on, :frictionless,
                    config: Arena::StrategyRegistry.permitted_config)
    end

    def form_params
      params.permit(:strategy_key, :horizon, :starts_on, :ends_on, :frictionless,
                    config: Arena::StrategyRegistry.permitted_config)
    end
  end
end
