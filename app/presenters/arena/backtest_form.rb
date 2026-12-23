# frozen_string_literal: true

module Arena
  # The strategy fields are the agent form's, so a backtest can become an agent with the same settings.
  class BacktestForm
    DEFAULT_YEARS = 10

    delegate :strategy_options, :selected_strategy_key, :strategy_groups, :template, :rule_rows, :rulebook,
             :chosen_assets, :frictionless_selected?, to: :@strategy_fields

    def self.build(params:, viewer:, backtest: nil)
      new(params: params, viewer: viewer, backtest: backtest)
    end

    def initialize(params:, viewer:, backtest:)
      @params = params
      @viewer = viewer
      @backtest = backtest || Arena::Backtest.new
      @latest = Asset.newest_price_date || Date.current
      @origin = Arena::Backtest.without_series.find_by(token: params[:from]) if params[:from].present?
      @earlier = @origin if params[:strategy_key].blank? # what was just submitted wins over it
      @prefill = prefill_agent(params[:agent], viewer) || @earlier
      @strategy_fields = AgentForm.build(params: params.to_h.symbolize_keys.merge(prefill_params))
    end

    attr_reader :backtest, :latest, :origin

    def errors
      @backtest.errors.full_messages
    end

    def upgrade_for_more?
      @viewer&.free? && @backtest.errors.of_kind?(:base, :daily_limit)
    end

    def pro_daily_limit = Entitlement::PRO_DAILY_BACKTESTS
    def free_daily_limit = Entitlement::FREE_DAILY_BACKTESTS

    # The template's stored result on the same assets, if there is one. None has a stop-loss or a profit target.
    def example
      return @example if defined?(@example)

      @example = (template&.example(symbol: rulebook.symbols.first) unless rulebook.symbols.many? || rulebook.limits?)
    end

    def template_params(template)
      kept = { symbols: rulebook.symbols, stop_loss: rulebook.stop_loss, take_profit: rulebook.take_profit }
      { template: template.key, config: kept.compact_blank.presence }.compact
    end

    # Chosen by the test or agent it starts from, and not traded any more.
    def lost_symbols
      @prefill ? rulebook.symbols - chosen_assets.map(&:symbol) : []
    end

    def templates
      RuleTemplate.all
    end

    def horizon_options
      [[I18n.t("arena.backtests.form.never"), Agent::CONTINUOUS], *@strategy_fields.horizon_options]
    end

    def selected_horizon
      horizon = @params[:horizon].presence || @prefill&.horizon
      Agent::ALL_HORIZONS.include?(horizon) ? horizon : Agent::CONTINUOUS
    end

    # Never before the strategy can run, so an example or a refused date is right on the next click.
    def starts_on
      asked = @params[:starts_on].presence || @earlier&.starts_on
      asked = asked ? Date.iso8601(asked.to_s) : latest << (12 * DEFAULT_YEARS)
      [asked, first_runnable_day].compact.max.iso8601
    rescue Date::Error
      @params[:starts_on]
    end

    def ends_on
      @params[:ends_on].presence || (@earlier unless @earlier&.through_latest)&.ends_on&.iso8601 || latest.iso8601
    end

    private

    def first_runnable_day
      key = selected_strategy_key.to_s
      return unless StrategyRegistry.replayable?(key)

      agent = Agent.new(strategy_key: key, config: StrategyRegistry.config_for(key, @strategy_fields.selected_config))
      EarliestBacktestStartService.call(agent: agent) unless agent.rulebook&.invalid?
    end

    # An agent the viewer may see, whose strategy can be replayed.
    def prefill_agent(slug, viewer)
      agent = slug.presence && Agent.where("public = TRUE OR user_id = ?", viewer&.id).find_by(slug: slug)
      agent if agent && StrategyRegistry.replayable?(agent.strategy_key)
    end

    def prefill_params
      return {} unless @prefill

      { strategy_key: @prefill.strategy_key, config: StrategyRegistry.tunable_settings(@prefill.config),
        frictionless: @prefill.config["frictionless"] }
    end
  end
end
