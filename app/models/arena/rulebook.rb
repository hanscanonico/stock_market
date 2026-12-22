# frozen_string_literal: true

module Arena
  # A user's own strategy: buy while every buy rule holds, sell once any sell rule does. It trades a category, every
  # asset, or only +symbols+. See docs/adr/0020-arena-rules.md.
  class Rulebook
    include ActiveModel::Validations

    BUY_SLOTS = 3
    SELL_SLOTS = 2
    MAX_SYMBOLS = 10
    CATEGORIES = UniverseService::TRADEABLE_CATEGORIES
    RANKINGS = %w[strongest weakest].freeze
    FIELDS = [:category, :rank_by, { symbols: [], buy: Rule::FIELDS, sell: Rule::FIELDS }].freeze

    attr_reader :category, :symbols, :rank_by, :buy, :sell

    validates :category, inclusion: { in: CATEGORIES }, allow_nil: true
    validates :rank_by, inclusion: { in: RANKINGS }
    validates :buy, length: { maximum: BUY_SLOTS }
    validates :sell, length: { maximum: SELL_SLOTS }
    validate :buys_something
    validate :rules_are_valid
    validate :symbols_can_be_traded
    validate :crossing_has_a_sell_rule

    # +fields+ is a submitted form or a saved config; rows left empty are dropped.
    def self.build(fields)
      fields = fields.to_h.stringify_keys
      new(category: fields["category"].presence, symbols: symbols(fields["symbols"]),
          rank_by: fields["rank_by"].presence || RANKINGS.first,
          buy: rules(fields["buy"]), sell: rules(fields["sell"]))
    end

    def self.symbols(chosen)
      Array(chosen).map(&:to_s).compact_blank.map { |symbol| SymbolsNames::Successors.current(symbol) }.uniq.sort
    end
    private_class_method :symbols

    def self.rules(rows)
      rows = rows.values if rows.respond_to?(:values)
      Array(rows).grep(Hash).reject { |row| row.stringify_keys["indicator_kind"].blank? }.map { |row| Rule.build(row) }
    end
    private_class_method :rules

    def initialize(category:, symbols:, rank_by:, buy:, sell:)
      @category = category if symbols.empty?
      @symbols = symbols
      @rank_by = rank_by
      @buy = buy
      @sell = sell
    end

    def rules
      @rules ||= buy + sell
    end

    def rows_needed
      rules.flat_map(&:indicator_specs).map { |spec| Indicators::ConditionEvaluationService.window_for(spec) }.max || 0
    end

    # The alerts that fire on every trade it makes: { buy: ..., sell: ... }. Empty with several buy rules, or an exit
    # that can hold along with the entry: it would then trade on days no condition starts to hold.
    def alerts
      return {} unless buy.one? && sell.all? { |rule| starts_apart?(rule, buy.first) }

      exits = sell.one? ? sell.first.alert_when(starts: true) : (buy.first.alert_when(starts: false) if sell.empty?)
      { buy: buy.first.alert_when(starts: true), sell: exits }.compact
    end

    def to_config
      { "category" => category, "symbols" => symbols.presence, "rank_by" => rank_by, "buy" => buy.map(&:to_config),
        "sell" => sell.map(&:to_config) }.compact
    end

    private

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
                                           problem: rule.errors.full_messages.to_sentence)
        end
      end
    end

    def symbols_can_be_traded
      return if symbols.empty?
      return errors.add(:base, :too_many_symbols, count: MAX_SYMBOLS) if symbols.size > MAX_SYMBOLS

      refused = symbols - UniverseService.assets.where(symbol: symbols).pluck(:symbol)
      errors.add(:base, :untradeable_symbols, symbols: refused.to_sentence) if refused.any?
    end

    # A crossing holds for one day, so without a sell rule the next day would sell.
    def crossing_has_a_sell_rule
      errors.add(:base, :crossing_without_sell_rule) if sell.empty? && buy.any? { |rule| rule.valid? && rule.crosses? }
    end
  end
end
