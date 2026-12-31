# frozen_string_literal: true

module Arena
  # How many versions of a strategy a member tried on a test's assets over overlapping years, and what luck alone gives
  # the best of that many (docs/adr/0056-versions-tried.md).
  class Versions
    OVERLAPPING = <<~SQL.squish
      JOIN arena_backtests tested ON tested.user_id = arena_backtests.user_id
        AND tested.traded_symbols = arena_backtests.traded_symbols
        AND arena_backtests.starts_on <= tested.ends_on AND arena_backtests.ends_on >= tested.starts_on
    SQL
    # Rulebook buys while every buy rule holds and sells once any sell rule does: their order changes nothing.
    UNORDERED = %w[buy sell].freeze

    attr_reader :count, :random_dates, :symbols

    def self.of(backtest) = of_all([backtest])[backtest.id]

    # By id, for those of +backtests+ whose author tried more than one version.
    def self.of_all(backtests)
      counts = Backtest.reusable.joins(OVERLAPPING).where(tested: { id: backtests.map(&:id) })
                       .group("tested.id").pluck("tested.id", Arel.sql("COUNT(DISTINCT arena_backtests.rules_key)"))
      counts.to_h.select { |_id, count| count > 1 }.to_h do |id, count|
        backtest = backtests.find { it.id == id }
        [id, new(count: count, random_dates: backtest.random_dates, symbols: backtest.traded_symbols.split)]
      end
    end

    # The same rules with or without costs are one version.
    def self.rules_key(strategy_key:, horizon:, config:)
      settings = StrategyRegistry.tunable_settings(sorted(JSON.parse(config.to_json)))
      settings = settings.to_h { |key, value| [key, UNORDERED.include?(key) ? value.sort_by(&:to_json) : value] }
      Digest::SHA256.hexdigest([strategy_key, horizon, settings].to_json)
    end

    # As stored, keys in order: a form and the database list them differently.
    def self.sorted(value)
      case value
      when Hash then value.sort.to_h { |key, inner| [key, sorted(inner)] }
      when Array then value.map { sorted(it) }
      else value
      end
    end
    private_class_method :sorted

    def initialize(count:, random_dates:, symbols:)
      @count = count
      @random_dates = random_dates
      @symbols = symbols
    end

    # A result that random dates matched or beat owes nothing to luck that needs pointing out.
    def luck? = random_dates&.beat_most? || false

    # The chance that at least one of +count+ versions without any skill beats as many random dates.
    def luck_pct
      (1 - ((1 - random_dates.chance_alone)**count)) * 100 if luck?
    end
  end
end
