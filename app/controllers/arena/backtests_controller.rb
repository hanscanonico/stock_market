# frozen_string_literal: true

module Arena
  # Anyone can write a strategy and read a shared result; running one needs an account.
  class BacktestsController < ApplicationController
    MAX_RETURN_PATH = 1500 # the session cookie holds 4 KB, and encryption doubles each character

    before_action :authenticate_user!, only: %i[index compare update]

    def index
      @page = Arena::MyBacktestsPage.build(user: current_user, paginate: method(:pagy))
    end

    def compare
      @page = Arena::ComparedBacktestsPage.build(user: current_user, tokens: params.permit(tests: [])[:tests])
    end

    def show
      @page = Arena::BacktestPage.build(
        token: params[:token], viewer: current_user, ability: current_ability,
        paginate: ->(scope) { pagy(scope, limit: Arena::BacktestPage::ROUNDS_PER_PAGE) }
      )
    end

    def new
      @form = Arena::BacktestForm.build(params: prefill_params, viewer: current_user)
      return unless turbo_frame_request_id == Arena::FormExamples::FRAME

      render partial: "examples", formats: :html, locals: { form: @form }
    end

    def create
      backtest = Arena::BacktestCreationService.call(user: current_user || User.new, params: form_params)

      if backtest.persisted?
        notice = t("arena.backtests.flash.reopened") unless backtest.previously_new_record?
        redirect_to arena_backtest_path(backtest), notice: notice
      elsif backtest.errors.empty?
        ask_to_sign_up
      else
        @form = Arena::BacktestForm.build(params: form_params, viewer: current_user, backtest: backtest)
        render :new, status: :unprocessable_content, formats: :html
      end
    end

    def update
      backtest = current_user.arena_backtests.without_series.find_by!(token: params.expect(:token))
      flash = if backtest.update(params.expect(backtest: [:name]))
                { notice: t("arena.backtests.saved.#{backtest.name ? 'kept' : 'removed'}") }
              else
                { alert: backtest.errors.full_messages.to_sentence }
              end
      redirect_to arena_backtest_path(backtest), flash
    end

    private

    # The strategy just written comes back filled in after signing up or in.
    def ask_to_sign_up
      written = new_arena_backtest_path(filled_in(form_params.to_h))
      kept = written.size <= MAX_RETURN_PATH
      store_location_for(:user, kept ? written : new_arena_backtest_path)
      redirect_to new_user_registration_path, notice: t("gates.arena_backtest_signup#{'_only' unless kept}")
    end

    # The form sends every slot it shows; without the empty ones a strategy is half as long.
    def filled_in(fields)
      fields = fields.transform_values { |value| value.is_a?(Hash) ? filled_in(value) : value }.compact_blank
      fields.key?("comparator") && !fields.key?("indicator_kind") ? {} : fields
    end

    def prefill_params
      params.permit(:agent, :template, :from, :strategy_key, :horizon, :starts_on, :ends_on, :frictionless, :keep_years,
                    config: Arena::StrategyRegistry.permitted_config)
    end

    def form_params
      params.permit(:from, :strategy_key, :horizon, :starts_on, :ends_on, :frictionless, :keep_years,
                    config: Arena::StrategyRegistry.permitted_config)
    end
  end
end
