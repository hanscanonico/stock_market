# frozen_string_literal: true

module Assistant
  # How a strategy of the Alpha Arena is asked for and described, for an agent as for a backtest.
  module StrategyTerms
    include Condition

    SELECTABLE = Arena::StrategyRegistry.user_selectable
    STRATEGY, REPLAYABLE_STRATEGY = [SELECTABLE, Arena::StrategyRegistry.replayable].map do |entries|
      { type: "string", enum: entries.keys.map(&:to_s),
        description: entries.keys.map { |key| "#{key}: #{I18n.t("arena.strategies.#{key}", locale: :en)}" }.join(" ") }
    end.freeze
    DEFAULTS = SELECTABLE.transform_values { |entry| entry.params.transform_values { |range| range[:default] } }
    USUAL_PLACES = Arena::StrategyRegistry::TOP_N.fetch(:default)
    OTHER_PLACES = DEFAULTS.filter_map do |key, numbers|
      "#{numbers[:top_n]} for #{key}" unless [nil, USUAL_PLACES].include?(numbers[:top_n])
    end.join(", ")
    NUMBERS_IN_WORDS = {
      top_n: "The most assets held at once: #{USUAL_PLACES} unless given (#{OTHER_PLACES}), never more than the " \
             "symbols given. custom_rules and assistant_picks split their cash equally between their free places, " \
             "and rotation all it has between its places, so an empty place stays in cash. The others split their " \
             "cash between what they buy that day. Only fixed_mix and rotation cut back a holding that grew.",
      months: "For rotation: over how many months it compares what the assets gained. " \
              "#{DEFAULTS.dig(:rotation, :months)} unless given"
    }.freeze
    NUMBERS = SELECTABLE.values.flat_map { |entry| entry.params.keys }.uniq.index_with do |name|
      readers = SELECTABLE.transform_values { |entry| entry.params[name] }.compact
      ranges = readers.map { |key, range| "#{key}: #{range[:min]} to #{range[:max]}, #{range[:default]} unless given" }
      { type: "integer", minimum: readers.values.pluck(:min).min, maximum: readers.values.pluck(:max).max,
        description: NUMBERS_IN_WORDS.fetch(name) { ranges.join(". ") } }
    end.freeze
    RULE_INDICATORS = ["price", *Arena::Rule.configs.map { |config| config.kind.to_s }].freeze
    WATCH = {
      type: "string", maxLength: 40,
      description: "The symbol of another instrument that this rule reads instead of the asset it trades, such as " \
                   "^VIX or QQQ; the asset traded unless given. Its price can then be set against a threshold, in " \
                   "that instrument's own unit: points for an index, its currency for a share. Only is_above and " \
                   "is_below, as the two markets don't close on the same days. On a day the asset traded has a " \
                   "close, the rule reads the instrument's last close known by then"
    }.freeze
    RULE = {
      type: "object", required: NEEDED, additionalProperties: false,
      properties: { **CONDITION, indicator: { type: "string", enum: RULE_INDICATORS }, watch: WATCH }
    }.freeze
    PERCENT = { type: "number", description: "In percent, for custom_rules" }.freeze
    SYMBOL = { type: "string", maxLength: 40 }.freeze
    # Read by more than one recipe, so each says what it is for all of them.
    SYMBOLS = { type: "array", items: SYMBOL, maxItems: Arena::Recipe::MAX_SYMBOLS,
                description: "For custom_rules: the only assets it trades, in place of a category. For rotation: " \
                             "those it chooses from" }.freeze
    REBALANCE = { type: "string", enum: [Arena::Mix, Arena::Rotation].flat_map { |recipe| recipe::SCHEDULE.keys }.uniq,
                  description: "For fixed_mix: how often it goes back to its percentages, never being one answer; " \
                               "every year unless given. For rotation: how often it chooses again, counted from its " \
                               "first day; every month unless given" }.freeze
    OWN_SETTINGS = {
      Arena::Rulebook => {
        buy: { type: "array", items: RULE, maxItems: Arena::Rulebook::BUY_SLOTS,
               description: "For custom_rules: it buys while all of these hold" },
        sell: { type: "array", items: RULE, maxItems: Arena::Rulebook::SELL_SLOTS,
                description: "It sells once any of these holds, or once a buy rule stops holding if there are none" },
        category: { type: "string", enum: Arena::Rulebook::CATEGORIES, description: "What custom_rules trades" },
        symbols: SYMBOLS,
        rank_by: { type: "string", enum: Arena::Rulebook::RANKINGS, description: "Which to buy first" },
        **Arena::Rulebook::LIMITS.keys.index_with { PERCENT }
      },
      Arena::Mix => {
        mix: { type: "array", maxItems: Arena::Mix::MAX_SYMBOLS,
               items: { type: "object", required: %w[symbol percent], additionalProperties: false,
                        properties: { symbol: SYMBOL, percent: { type: "number" } } },
               description: "For fixed_mix: each asset and its percentage of the money, from 1 to 100. " \
                            "What they leave stays in cash" },
        rebalance: REBALANCE
      },
      Arena::Rotation => {
        symbols: SYMBOLS, rebalance: REBALANCE,
        refuge: { **SYMBOL, description: "For rotation: what it holds in place of a choice that fell over those " \
                                         "months, a symbol or cash. Unless given, it holds what fell all the same" }
      }
    }.freeze
    SETTINGS = {
      type: "object", additionalProperties: false, properties: { **NUMBERS, **OWN_SETTINGS.values.reduce(:merge) }
    }.freeze

    private

    def strategy_params(strategy, settings)
      refuse_unread(strategy, settings)
      refuse_out_of_range(strategy, settings)
      config = config_of(settings)
      refuse_more_places_than_symbols(config)
      { strategy_key: strategy, config: config }
    end

    # The registry would leave them out without a word, and the test would not be the one asked for.
    def refuse_unread(strategy, settings)
      entry = SELECTABLE.fetch(strategy.to_sym)
      read = entry.params.keys + OWN_SETTINGS.fetch(entry.recipe, {}).keys
      unread = settings.keys - read
      return if unread.empty?

      raise Refusal, I18n.t("assistant.unread_settings", strategy: strategy, unread: unread.to_sentence,
                                                         read: read.join(", "))
    end

    # The registry would bring it back into the range without a word.
    def refuse_out_of_range(strategy, settings)
      SELECTABLE.fetch(strategy.to_sym).params.each do |name, range|
        next if settings.fetch(name, range[:min]).between?(range[:min], range[:max])

        raise Refusal, I18n.t("assistant.out_of_range", strategy: strategy, setting: name, given: settings[name],
                                                        min: range[:min], max: range[:max])
      end
    end

    # The registry would take the others away without a word, and with them their share of the cash.
    def refuse_more_places_than_symbols(config)
      places, symbols = config.values_at("top_n", "symbols")
      return if places.nil? || symbols.blank? || places <= symbols.uniq.size

      raise Refusal, I18n.t("assistant.more_places_than_symbols", places: places, count: symbols.uniq.size)
    end

    def config_of(settings)
      sides = settings.slice(:buy, :sell).transform_values { |rules| rules.map { |rule| rule_of(**rule) } }
      symbols = settings.slice(:symbols).transform_values { |named| named.map { |symbol| asset_named(symbol).symbol } }
      mix = settings.slice(:mix).transform_values do |parts|
        parts.map { |part| { **part, symbol: asset_named(part[:symbol]).symbol } }
      end
      { **settings, **sides, **symbols, **mix, **refuge_in(settings) }.deep_stringify_keys
    end

    def rule_of(watch: nil, **condition)
      { **condition_of(**condition), watch: (asset_named(watch).symbol if watch) }.compact
    end

    def refuge_in(settings)
      cash = Arena::Rotation::CASH
      settings.slice(:refuge).transform_values { |refuge| refuge.casecmp?(cash) ? cash : asset_named(refuge).symbol }
    end

    # +record+ is an agent or a backtest: both keep the settings as they were understood.
    def strategy_of(record)
      recipe = record.recipe
      does = if recipe then helpers.arena_recipe_sentences(recipe, in_rounds: !record.continuous?)
             else [Arena::StrategyRegistry.description_for(record.strategy_key)]
             end
      own = recipe.is_a?(Arena::Rulebook) ? rules_of(recipe) : (recipe&.to_config || {})
      { strategy: record.strategy_label, does: does,
        settings: Arena::StrategyRegistry.settings_for(record.strategy_key, record.config).merge(own),
        trading_costs: (false if record.config["frictionless"]) }.compact
    end

    # As SETTINGS takes them.
    def rules_of(rulebook)
      { symbols: rulebook.symbols, category: rulebook.category, rank_by: rulebook.rank_by,
        buy: rulebook.buy.map { |rule| terms_of(rule) }, sell: rulebook.sell.map { |rule| terms_of(rule) },
        **rulebook.limits }.compact_blank
    end
  end
end
