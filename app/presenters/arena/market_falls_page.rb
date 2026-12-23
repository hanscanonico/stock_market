# frozen_string_literal: true

module Arena
  # Whether the ready-made strategies lost less than holding when prices fell, and what was left of it afterwards.
  class MarketFallsPage
    DEEP = 20 # in percent, over every asset
    SYMBOL = "SPY"
    SHALLOW = 10 # in percent, for the falls of SYMBOL shown one by one

    # The two changes are medians.
    Row = Data.define(:template, :total, :less, :change_pct, :backs, :ahead, :back_pct)

    # Nil until a test went through a deep fall.
    def self.build(singles = SingleAssetResults.build)
      new(singles) if singles.deepest_fall_pct.to_f <= -DEEP
    end

    def initialize(singles)
      @singles = singles
    end

    delegate :symbols, :counts, :starts_on, :data_through, to: :@singles

    # From the strategy that fell the least to the one that fell the most.
    def rows
      @rows ||= outcomes.group_by(&:key).map { |key, own| row(RuleTemplate.find(key), own) }
                        .sort_by { |row| -row.change_pct }
    end

    def total = rows.sum(&:total)
    def less = rows.sum(&:less)
    def backs = rows.sum(&:backs)
    def ahead = rows.sum(&:ahead)

    def falls_count = every_fall.size
    def holding_change_pct = Median.of(every_fall.map(&:change_pct))
    def holding_back_pct = Median.of(every_fall.filter_map(&:back_pct))

    # The falls of SYMBOL, newest first.
    def falls = @falls ||= one_asset.map(&:fall).uniq(&:high_on).sort_by(&:high_on).reverse
    def outcome(template, fall) = by_fall[[template.key, fall.high_on]]
    def asset_slug = SYMBOL.downcase

    private

    def row(template, own)
      backs = own.filter_map(&:back_pct)
      Row.new(template: template, total: own.size, less: own.count(&:fell_less?),
              change_pct: Median.of(own.map(&:change_pct)), backs: backs.size, ahead: own.count(&:ahead?),
              back_pct: Median.of(backs))
    end

    # Each fall once, whatever the number of strategies that went through it.
    def every_fall = @every_fall ||= outcomes.uniq { |outcome| [outcome.symbol, outcome.fall.high_on] }.map(&:fall)

    def outcomes = @outcomes ||= MarketFallsService.call(at_least: DEEP)
    def one_asset = @one_asset ||= MarketFallsService.call(at_least: SHALLOW, symbols: [SYMBOL])
    def by_fall = @by_fall ||= one_asset.index_by { |outcome| [outcome.key, outcome.fall.high_on] }
  end
end
