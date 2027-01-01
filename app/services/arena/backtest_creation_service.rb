# frozen_string_literal: true

module Arena
  # Returns the run to show: a new queued one, the user's earlier run of the same settings over the same prices
  # (which doesn't count against the limits), or an unsaved one: with its errors, or none for a visitor's unsaved User.
  class BacktestCreationService
    include Callable

    # Lets the result page subscribe to the run's broadcast before a short replay can finish.
    START_DELAY = 3.seconds

    # +kept_for+: the test whose rules to run on the years it kept for the end (docs/adr/0056-versions-tried.md).
    def initialize(user:, params:, kept_for: nil)
      @user = user
      @params = kept_for ? kept_years_params(kept_for) : params
      @kept_for = kept_for
    end

    def call
      shown = @kept_for && kept_years_run
      return shown if shown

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
      config = @kept_for&.config ||
               StrategyRegistry.config_for(strategy_key, @params[:config] || {}, frictionless: @params[:frictionless])
      backtest = @user.arena_backtests.new(strategy_key: strategy_key, horizon: @params[:horizon].to_s, config: config,
                                           starts_on: date_param(:starts_on), origin: origin, kept_for: @kept_for)
      assign_window(backtest) if StrategyRegistry.replayable?(strategy_key)
      backtest.fingerprint = Backtest.fingerprint_for(**backtest.attributes.symbolize_keys.slice(
        :strategy_key, :horizon, :config, :starts_on, :ends_on, :data_through
      ))
      backtest
    end

    def assign_window(backtest)
      assign_window_end(backtest)
      backtest.starts_on = usual_start(backtest) unless @params.key?(:starts_on)
      keep_last_years(backtest) if @params[:keep_years] == "1"
      backtest.through_latest = false if backtest.kept_until || backtest.kept_for
      backtest.data_through = data_through(backtest)
    end

    def keep_last_years(backtest)
      backtest.kept_until = backtest.ends_on
      backtest.ends_on = backtest.kept_until << (12 * Backtest::KEPT_YEARS)
    end

    def kept_years_params(kept)
      { strategy_key: kept.strategy_key, horizon: kept.horizon, starts_on: (kept.ends_on + 1).iso8601,
        ends_on: kept.kept_until.iso8601 }
    end

    # In step with BacktestForm#starts_on. An end before the first prices is refused with the date they start.
    def usual_start(backtest)
      years_ago = backtest.ends_on << (12 * Backtest::USUAL_YEARS)
      earliest = earliest_start(backtest) unless backtest.agent.recipe&.invalid?
      earliest&.before?(backtest.ends_on) ? [years_ago, earliest].max : years_ago
    end

    def earliest_start(backtest) = @earliest_start ||= earliest_service(backtest).call
    def earliest_service(backtest) = @earliest_service ||= EarliestBacktestStartService.new(agent: backtest.agent)

    def origin
      Backtest.without_series.find_by(token: @params[:from].to_s) if @params[:from].present?
    end

    # The newest bar of the strategy's own universe: a narrow one such as Gold Bug's ends at its own last session.
    def assign_window_end(backtest)
      newest = universe(backtest).newest_price_date
      requested = date_param(:ends_on)
      backtest.through_latest = newest.present? && (requested.nil? || requested >= newest)
      backtest.ends_on = backtest.through_latest ? newest : (requested || Date.current)
    end

    def data_through(backtest)
      Assets::Value.where(asset_id: universe(backtest).select(:id))
                   .where(date: (backtest.ends_on - 14)..backtest.ends_on).maximum(:date)
    end

    def universe(backtest) = @universe ||= UniverseService.candidates(backtest.agent)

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
        watched = earliest_service(backtest).watched_starts.key(earliest)
        backtest.errors.add(:starts_on, watched ? :before_watched_history : :before_history,
                            date: I18n.l(earliest), asset: watched && Asset.named(watched).name_in_text)
      end
      backtest.errors.empty?
    end

    # Compared from now on with the test the user has just started from. The kept years of a test are run once.
    def earlier_run(backtest)
      run = if backtest.kept_for then kept_years_run
            else
              @user.arena_backtests.reusable.where(fingerprint: backtest.fingerprint, kept_until: backtest.kept_until,
                                                   kept_for: nil).order(:created_at).last
            end
      run&.update_columns(origin_id: backtest.origin_id) unless [nil, run&.id].include?(backtest.origin_id)
      run
    end

    def kept_years_run = @user.arena_backtests.reusable.where(kept_for: @kept_for).order(:created_at).last

    def within_limits?(backtest)
      if @user.arena_backtests.in_progress.exists?
        backtest.errors.add(:base, :run_in_progress)
      elsif !backtest.kept_for && !Entitlement.daily_backtest_quota_left?(@user)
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
