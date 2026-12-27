# frozen_string_literal: true

module Arena
  # Returns the run to show: a new queued one, the user's earlier run of the same settings over the same prices
  # (which doesn't count against the limits), or an unsaved one: with its errors, or none for a visitor's unsaved User.
  class BacktestCreationService
    include Callable

    # Lets the result page subscribe to the run's broadcast before a short replay can finish.
    START_DELAY = 3.seconds

    def initialize(user:, params:)
      @user = user
      @params = params
    end

    def call
      backtest = build
      return backtest unless backtest.valid? && window_allowed?(backtest)

      @user.persisted? ? submit(backtest) : backtest
    end

    private

    # Serializes a user's submissions, so two tabs cannot both pass the limits.
    def submit(backtest)
      shown = @user.with_lock { earlier_run(backtest) || (within_limits?(backtest) && backtest.save! && backtest) }
      return backtest unless shown

      BacktestJob.set(wait: START_DELAY).perform_later(backtest) if shown.equal?(backtest)
      shown
    end

    def build
      strategy_key = @params[:strategy_key].to_s
      config = StrategyRegistry.config_for(strategy_key, @params[:config] || {}, frictionless: @params[:frictionless])
      backtest = @user.arena_backtests.new(strategy_key: strategy_key, horizon: @params[:horizon].to_s, config: config,
                                           starts_on: date_param(:starts_on), origin: origin)
      assign_window(backtest) if StrategyRegistry.replayable?(strategy_key)
      backtest.fingerprint = Backtest.fingerprint_for(**backtest.attributes.symbolize_keys.slice(
        :strategy_key, :horizon, :config, :starts_on, :ends_on, :data_through
      ))
      backtest
    end

    def assign_window(backtest)
      assign_window_end(backtest)
      backtest.starts_on = usual_start(backtest) unless @params.key?(:starts_on)
    end

    # In step with BacktestForm#starts_on. An end before the first prices is refused with the date they start.
    def usual_start(backtest)
      years_ago = (backtest.ends_on || Date.current) << (12 * Backtest::USUAL_YEARS)
      earliest = earliest_start(backtest) unless backtest.agent.rulebook&.invalid?
      earliest&.before?(backtest.ends_on) ? [years_ago, earliest].max : years_ago
    end

    def earliest_start(backtest) = @earliest_start ||= EarliestBacktestStartService.call(agent: backtest.agent)

    def origin
      Backtest.without_series.find_by(token: @params[:from].to_s) if @params[:from].present?
    end

    # The newest bar of the strategy's own universe: a narrow one such as Gold Bug's ends at its own last session.
    def assign_window_end(backtest)
      universe = UniverseService.candidates(backtest.agent)
      newest = universe.newest_price_date
      requested = date_param(:ends_on)
      backtest.through_latest = newest.present? && (requested.nil? || requested >= newest)
      backtest.ends_on = backtest.through_latest ? newest : requested
      return if backtest.ends_on.nil?

      backtest.data_through = Assets::Value.where(asset_id: universe.select(:id))
                                           .where(date: (backtest.ends_on - 14)..backtest.ends_on).maximum(:date)
    end

    def date_param(key)
      Date.iso8601(@params[key].to_s)
    rescue Date::Error
      nil
    end

    def window_allowed?(backtest)
      earliest = earliest_start(backtest)
      if earliest.nil?
        reason = backtest.universe_symbols.any? ? :too_little_history : :book_never_fills
        backtest.errors.add(:base, reason, count: backtest.agent.strategy.top_n)
      elsif backtest.starts_on < earliest
        backtest.errors.add(:starts_on, :before_history, date: I18n.l(earliest))
      end
      backtest.errors.empty?
    end

    # Compared from now on with the test the user has just started from.
    def earlier_run(backtest)
      run = @user.arena_backtests.reusable.without_series
                 .where(fingerprint: backtest.fingerprint).order(:created_at).last
      run&.update_columns(origin_id: backtest.origin_id) unless [nil, run&.id].include?(backtest.origin_id)
      run
    end

    def within_limits?(backtest)
      if @user.arena_backtests.in_progress.exists?
        backtest.errors.add(:base, :run_in_progress)
      elsif !Entitlement.daily_backtest_quota_left?(@user)
        refuse_over_daily_limit(backtest)
      end
      backtest.errors.empty?
    end

    def refuse_over_daily_limit(backtest)
      limit = Entitlement.daily_backtest_limit(@user)
      backtest.errors.add(:base, :daily_limit, count: limit)
      Funnel::TrackService.call(user: @user, event: :backtest_limit_reached,
                                properties: { limit:, strategy_key: backtest.strategy_key, horizon: backtest.horizon })
    end
  end
end
