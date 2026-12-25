# frozen_string_literal: true

module Arena
  # A user's own strategy: buy while every buy rule holds, sell once any sell rule does or a limit is reached. It
  # trades a category, every asset, or only +symbols+. See docs/adr/0020-arena-rules.md and 0025-exit-limits.md.
  class Rulebook
    include ActiveModel::Validations

    BUY_SLOTS = 3
    SELL_SLOTS = 2
    MAX_SYMBOLS = 10
    CATEGORIES = UniverseService::TRADEABLE_CATEGORIES
    RANKINGS = %w[strongest weakest].freeze
    # In percent: of the price paid, or of the highest close since then for the trailing stop.
    LIMITS = { stop_loss: 1..90, take_profit: 1..1000, trailing_stop: 1..90 }.freeze
    FIELDS = [:category, :rank_by, *LIMITS.keys, { symbols: [], buy: Rule::FIELDS, sell: Rule::FIELDS }].freeze

    attr_reader :category, :symbols, :rank_by, :buy, :sell, *LIMITS.keys

    validates :category, inclusion: { in: CATEGORIES }, allow_nil: true
    validates :rank_by, inclusion: { in: RANKINGS }
    validates :buy, length: { maximum: BUY_SLOTS }
    validates :sell, length: { maximum: SELL_SLOTS }
    validate :buys_something
    validate :rules_are_valid
    validate :symbols_can_be_traded
    validate :crossing_has_a_sell_rule
    validate :limits_can_be_reached

    # +fields+ is a submitted form or a saved config; rows left empty are dropped.
    def self.build(fields)
      fields = fields.to_h.stringify_keys
      new(category: fields["category"].presence, symbols: symbols(fields["symbols"]),
          rank_by: fields["rank_by"].presence || RANKINGS.first,
          buy: rules(fields["buy"]), sell: rules(fields["sell"]),
          **LIMITS.keys.index_with { |limit| percent(fields[limit.to_s]) })
    end

    # What isn't a number stays as typed, for the form to show with its error.
    def self.percent(value)
      number = Float(value.to_s.tr(",", "."), exception: false)
      number&.finite? ? number : value.presence
    end
    private_class_method :percent

    def self.symbols(chosen)
      Array(chosen).map(&:to_s).compact_blank.map { |symbol| SymbolsNames::Successors.current(symbol) }.uniq.sort
    end
    private_class_method :symbols

    def self.rules(rows)
      rows = rows.values if rows.respond_to?(:values)
      Array(rows).grep(Hash).reject { |row| row.stringify_keys["indicator_kind"].blank? }.map { |row| Rule.build(row) }
    end
    private_class_method :rules

    def initialize(category:, symbols:, rank_by:, buy:, sell:, stop_loss: nil, take_profit: nil, trailing_stop: nil)
      @category = category if symbols.empty?
      @symbols = symbols
      @rank_by = rank_by
      @buy = buy
      @sell = sell
      @stop_loss = stop_loss
      @take_profit = take_profit
      @trailing_stop = trailing_stop
    end

    # Without a sell rule, a buy rule that stops holding sells, unless a limit that can sell at a gain says when to.
    def sells_by_default?
      sell.empty? && take_profit.nil? && !trails?
    end

    # The block gives the state of a rule: :holds, :does_not_hold, or :cant_tell when the data can't say, which never
    # trades.
    def buys? = buy.all? { |rule| yield(rule) == :holds }
    def sells?(&) = sells_by_default? ? buy_ended?(&) : sell.any? { |rule| yield(rule) == :holds }
    def buy_ended? = buy.any? { |rule| yield(rule) == :does_not_hold }

    def limits
      LIMITS.keys.index_with { |limit| public_send(limit) }.compact
    end

    def trails? = trailing_stop.present?

    # +peak+ is the highest close since the purchase, which only a trailing stop reads.
    def limit_reached?(paid:, close:, peak: nil)
      fallen?(close, from: paid, by: stop_loss) || fallen?(close, from: peak, by: trailing_stop) ||
        (take_profit.present? && close >= paid * (1 + (take_profit.to_d / 100)))
    end

    def rules
      @rules ||= buy + sell
    end

    # Whether +bar+, that of a day in progress, holds what the rules read.
    def readable_from?(bar) = rules.all? { |rule| rule.readable_from?(bar) }

    def rows_needed
      rules.flat_map(&:indicator_specs).map { |spec| Indicators::ConditionEvaluationService.window_for(spec) }.max || 0
    end

    # The alerts that fire on every trade it makes: { buy: ..., sell: ... }. Empty with several buy rules, or an exit
    # that can hold along with the entry: it would then trade on days no condition starts to hold.
    def alerts
      return {} unless buy.one? && sell.all? { |rule| starts_apart?(rule, buy.first) }

      { buy: buy.first.alert_when(starts: true), sell: exit_alert }.compact
    end

    def to_config
      { "category" => category, "symbols" => symbols.presence, "rank_by" => rank_by, "buy" => buy.map(&:to_config),
        "sell" => sell.map(&:to_config), **limits.stringify_keys }.compact
    end

    private

    def fallen?(close, from:, by:)
      by.present? && close <= from * (1 - (by.to_d / 100))
    end

    def exit_alert
      return sell.first.alert_when(starts: true) if sell.one?

      buy.first.alert_when(starts: false) if sells_by_default?
    end

    def starts_apart?(exit, entry)
      exit.excludes?(entry) || (exit.crosses? && entry.crosses?)
    end

    def buys_something
      errors.add(:base, :no_buy_rule) if buy.empty?
    end

    def rules_are_valid
      { buy: buy, sell: sell }.each do |side, side_rules|
        side_rules.each.with_index(1) do |rule, position|
          next if rule.valid?

          errors.add(:base, :invalid_rule, side: I18n.t("arena.rules.#{side}"), position: position,
                                           problem: rule.errors.full_messages.map(&:downcase_first).to_sentence)
        end
      end
    end

    def symbols_can_be_traded
      return if symbols.empty?
      return errors.add(:base, :too_many_symbols, count: MAX_SYMBOLS) if symbols.size > MAX_SYMBOLS

      refused = symbols - UniverseService.assets.where(symbol: symbols).pluck(:symbol)
      errors.add(:base, :untradeable_symbols, symbols: refused.to_sentence) if refused.any?
    end

    def limits_can_be_reached
      LIMITS.each do |limit, range|
        value = public_send(limit)
        errors.add(:base, :"#{limit}_out_of_range") unless value.nil? || (value.is_a?(Float) && range.cover?(value))
      end
    end

    # A crossing holds for one day, so without a sell rule the next day would sell.
    def crossing_has_a_sell_rule
      return unless sells_by_default? && buy.any? { |rule| rule.valid? && rule.crosses? }

      errors.add(:base, :crossing_without_sell_rule)
    end
  end
end
