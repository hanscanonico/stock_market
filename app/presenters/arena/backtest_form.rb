# frozen_string_literal: true

module Arena
  # The strategy fields are the agent form's, so a backtest can become an agent with the same settings.
  class BacktestForm
    delegate :selected_strategy_key, :selected_config, :rulebook, :chosen_assets, :frictionless_selected?,
             to: :strategy_fields

    def self.build(params:, viewer:, backtest: nil)
      new(params: params, viewer: viewer, backtest: backtest)
    end

    def initialize(params:, viewer:, backtest:)
      @params = params = written_params(params)
      @viewer = viewer
      @backtest = backtest || Arena::Backtest.new
      @latest = Asset.newest_price_date || Date.current
      @origin = Arena::Backtest.without_series.find_by(token: params[:from]) if params[:from].present?
      @earlier = @origin if params[:strategy_key].blank? # what was just submitted wins over it
      @prefill = prefill_agent(params[:agent], viewer) || @earlier
      @strategy_fields = AgentForm.build(params: params.merge(prefill_params),
                                         strategies: StrategyRegistry.replayable)
    end

    attr_reader :backtest, :latest, :origin, :strategy_fields

    def errors
      @backtest.errors.full_messages
    end

    def upgrade_for_more? = @backtest.errors.of_kind?(:base, :daily_limit)

    def free_daily_limit = Entitlement::FREE_DAILY_BACKTESTS

    # "rules" for the visitor's own, the section of the classics of that kind, or "arena" for the site's own strategies.
    def kind
      return "rules" if StrategyRegistry.ruled?(selected_strategy_key)

      Classic.kinds.find { |known| known.strategy_key == selected_strategy_key }&.section || "arena"
    end

    def examples = @examples ||= FormExamples.new(self)

    # The stored result of the strategy in the form, if there is one.
    def example
      return @example if defined?(@example)

      @example = classic ? classic.result_without_series : (template_result if template)
    end

    # The ready-made strategy whose rules the form holds, whatever it trades there.
    def template
      return @template if defined?(@template)

      @template = (RuleTemplate.with_rules_of(rulebook) if kind == "rules")
    end

    # The well-known strategy that the one in the form is.
    def classic
      return @classic if defined?(@classic)

      @classic = Classic.same_as(selected_strategy_key, written_config)
    end

    # What another example keeps of the form: the limits, and the assets to trade unless they are this one's own list.
    def template_params(other)
      return { template: other.key } unless kind == "rules"

      list = rulebook.category.to_s if rulebook.symbols.empty? && !own_list?
      kept = { category: list, symbols: rulebook.symbols.presence, **rulebook.limits }.compact
      { template: other.key, config: kept.presence }.compact
    end

    # Whether the example in the form trades the list that it comes with.
    def own_list? = template.present? && rulebook.symbols.empty? && rulebook.category == template.config["category"]

    # Chosen by the test or agent it starts from, and not traded any more.
    def lost_symbols = @prefill&.recipe&.untradeable_symbols.to_a

    def horizon_options
      [[I18n.t("arena.backtests.form.never"), Agent::CONTINUOUS], *@strategy_fields.horizon_options]
    end

    def strategy_group = @strategy_fields.strategy_group(selected_strategy_key)

    # Whether a setting that the form folds away isn't the usual one.
    def unusual_run? = frictionless_selected? || selected_horizon != Agent::CONTINUOUS

    def selected_horizon
      horizon = @params[:horizon].presence || @prefill&.horizon
      Agent::ALL_HORIZONS.include?(horizon) ? horizon : Agent::CONTINUOUS
    end

    # Never before the strategy can run, so an example or a refused date is right on the next click.
    def starts_on
      asked = @params[:starts_on].presence || @earlier&.starts_on
      asked = asked ? Date.iso8601(asked.to_s) : latest << (12 * Backtest::USUAL_YEARS)
      [asked, first_runnable_day].compact.max.iso8601
    rescue Date::Error
      @params[:starts_on]
    end

    def ends_on
      @params[:ends_on].presence || earlier_end&.iso8601 || latest.iso8601
    end

    def keeps_years? = @params.key?(:keep_years) ? @params[:keep_years] == "1" : @earlier&.kept_until.present?

    private

    # A test that kept years for the end was asked to end on the last of them.
    def earlier_end
      @earlier.kept_until || @earlier.ends_on unless @earlier.nil? || @earlier.through_latest
    end

    # The home page's first test for an address that asks for nothing, the usual example for a strategy without a past.
    def written_params(params)
      params = params.to_h.symbolize_keys
      return opening.merge(params) if params.values_at(:agent, :config, :from, :strategy_key, :template).all?(&:blank?)

      StrategyRegistry.replayable?(params[:strategy_key]) ? params : params.except(:strategy_key)
    end

    def opening
      first = Example.find(TestedIdea::IDEAS.first, TestedIdea::ASSETS.first)
      first.result_without_series ? first.form_params : {}
    end

    # On its own list or on one asset: those that the site follows every day, or a stock of its weekly tests.
    def template_result
      same = Example.new(template: template, symbol: rulebook.symbols.first)
      return unless same.full_config == written_config

      same.result_without_series || (StockResult.recent.find_by(same.key) if same.symbol)
    end

    def written_config = @written_config ||= StrategyRegistry.config_for(selected_strategy_key, selected_config)

    def first_runnable_day
      key = selected_strategy_key.to_s
      return unless StrategyRegistry.replayable?(key)

      agent = Agent.new(strategy_key: key, config: written_config)
      EarliestBacktestStartService.call(agent: agent) unless agent.recipe&.invalid?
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
