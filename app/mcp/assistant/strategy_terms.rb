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
    NUMBERS = SELECTABLE.values.flat_map { |entry| entry.params.keys }.uniq.index_with do |name|
      readers = SELECTABLE.transform_values { |entry| entry.params[name] }.compact
      ranges = readers.map { |key, range| "#{key}: #{range[:min]} to #{range[:max]}, #{range[:default]} unless given" }
      { type: "integer", minimum: readers.values.pluck(:min).min, maximum: readers.values.pluck(:max).max,
        description: ranges.join(". ") }
    end.freeze
    PLACES = "The most assets held at once: 5 unless given (10 for market_baseline), never more than the symbols " \
             "given. custom_rules and assistant_picks split their cash equally between their free places, so an " \
             "empty place stays in cash. The others split it between what they buy that day. No strategy cuts back a " \
             "holding that grew."
    RULE_INDICATORS = ["price", *Arena::Rule.configs.map { |config| config.kind.to_s }].freeze
    RULE = {
      type: "object", required: NEEDED, additionalProperties: false,
      properties: { **CONDITION, indicator: { type: "string", enum: RULE_INDICATORS } }
    }.freeze
    PERCENT = { type: "number", description: "In percent, for custom_rules" }.freeze
    SETTINGS = {
      type: "object", additionalProperties: false,
      properties: {
        **NUMBERS,
        top_n: { **NUMBERS.fetch(:top_n), description: PLACES },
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
      refuse_unread(strategy, settings)
      refuse_out_of_range(strategy, settings)
      config = config_of(settings)
      refuse_more_places_than_symbols(config)
      { strategy_key: strategy, config: config }
    end

    # The registry would leave them out without a word, and the test would not be the one asked for.
    def refuse_unread(strategy, settings)
      read = SELECTABLE.fetch(strategy.to_sym).params.keys
      read += SETTINGS[:properties].keys - NUMBERS.keys if Arena::StrategyRegistry.ruled?(strategy)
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
      sides = settings.slice(:buy, :sell).transform_values { |rules| rules.map { |rule| condition_of(**rule) } }
      symbols = { symbols: settings[:symbols].map { |symbol| asset_named(symbol).symbol } } if settings[:symbols]
      { **settings, **sides, **symbols.to_h }.deep_stringify_keys
    end

    # +record+ is an agent or a backtest: both keep the settings as they were understood.
    def strategy_of(record)
      rulebook = record.rulebook
      does = rulebook ? helpers.arena_rulebook_sentences(rulebook) : [Arena::StrategyRegistry.description_for(record.strategy_key)]
      { strategy: Arena::StrategyRegistry.label_for(record.strategy_key), does: does,
        settings: Arena::StrategyRegistry.settings_for(record.strategy_key, record.config).merge(rules_of(rulebook)),
        trading_costs: (false if record.config["frictionless"]) }.compact
    end

    # As SETTINGS takes them.
    def rules_of(rulebook)
      return {} unless rulebook

      { symbols: rulebook.symbols, category: rulebook.category, rank_by: rulebook.rank_by,
        buy: rulebook.buy.map { |rule| terms_of(rule) }, sell: rulebook.sell.map { |rule| terms_of(rule) },
        **rulebook.limits }.compact_blank
    end
  end
end
