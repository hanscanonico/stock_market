# frozen_string_literal: true

module Assistant
  # How a strategy of the Alpha Arena is asked for and described, for an agent as for a backtest.
  module StrategyTerms
    STRATEGY = {
      type: "string", enum: Arena::StrategyRegistry.user_selectable.keys.map(&:to_s),
      description: "custom_rules follows the buy and sell rules in settings. The others: oversold_rsi buys the " \
                   "lowest RSI, momentum_5d the strongest, dog_of_week the weakest, bollinger_breakout closes above " \
                   "the band, all_weather the steadiest, market_baseline the most traded, goldbug the strongest " \
                   "commodities, crypto_degen the strongest crypto, random_monkey at random."
    }.freeze
    RULE_INDICATORS = ["price", *Arena::Rule.configs.map { |config| config.kind.to_s }].freeze
    RULE = {
      type: "object", required: Condition::NEEDED, additionalProperties: false,
      properties: { **Condition::CONDITION, indicator: { type: "string", enum: RULE_INDICATORS } }
    }.freeze
    PERCENT = { type: "number", description: "In percent, for custom_rules" }.freeze
    SETTINGS = {
      type: "object", additionalProperties: false,
      properties: {
        top_n: { type: "integer", description: "The most assets held at once, 1 to 10" },
        lookback: { type: "integer", description: "Days that momentum_5d, dog_of_week, goldbug, crypto_degen and " \
                                                  "all_weather look back" },
        rsi_period: { type: "integer", description: "For oversold_rsi" },
        max_rsi: { type: "integer", description: "For oversold_rsi" },
        bb_period: { type: "integer", description: "For bollinger_breakout" },
        buy: { type: "array", items: RULE, maxItems: Arena::Rulebook::BUY_SLOTS,
               description: "For custom_rules: it buys while all of these hold" },
        sell: { type: "array", items: RULE, maxItems: Arena::Rulebook::SELL_SLOTS,
                description: "It sells once any of these holds, or once a buy rule stops holding if there are none" },
        category: { type: "string", enum: Arena::Rulebook::CATEGORIES, description: "What custom_rules trades" },
        symbols: { type: "array", items: { type: "string", maxLength: 40 }, maxItems: Arena::Rulebook::MAX_SYMBOLS,
                   description: "The only assets that custom_rules trades, in place of a category" },
        rank_by: { type: "string", enum: Arena::Rulebook::RANKINGS, description: "Which to buy first" },
        **Arena::Rulebook::LIMITS.keys.index_with { PERCENT }
      }
    }.freeze

    private

    def strategy_params(strategy, settings)
      { strategy_key: strategy, config: config_of(settings) }
    end

    def config_of(settings)
      sides = settings.slice(:buy, :sell).transform_values { |rules| rules.map { |rule| condition_of(**rule) } }
      symbols = { symbols: settings[:symbols].map { |symbol| asset_named(symbol).symbol } } if settings[:symbols]
      { **settings, **sides, **symbols.to_h }.deep_stringify_keys
    end

    # +record+ is an agent or a backtest: both keep the settings as they were understood.
    def strategy_of(record)
      rulebook = record.rulebook
      does = rulebook ? helpers.arena_rulebook_sentences(rulebook) : [helpers.strip_tags(description_of(record))]
      { strategy: Arena::StrategyRegistry.label_for(record.strategy_key), does: does.join(" "),
        settings: Arena::StrategyRegistry.settings_for(record.strategy_key, record.config) }
    end

    def description_of(record) = Arena::StrategyRegistry.description_for(record.strategy_key)
    def rounded(value) = value&.to_f&.round(2)
  end
end
