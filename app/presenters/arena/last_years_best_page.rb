# frozen_string_literal: true

module Arena
  # Where the strategy that did best on an asset one year finished the next.
  class LastYearsBestPage
    # One asset over two years in a row: the first year's +best+ strategies, usually one, and what each strategy
    # returned in the second.
    Case = Data.define(:symbol, :year, :best, :returns, :holding_pct) do
      # The money is split equally between strategies that tied. Rounded, or the mean of equal returns could miss them.
      def return_pct = (returns.values_at(*best).sum / best.size).round(4)

      def place = returns.values.count { |other| other > return_pct } + 1
      def first? = place == 1
      def last_third? = place > returns.size * 2 / 3.0
      def beat_holding? = return_pct > holding_pct

      # The odds that a strategy picked at random came first.
      def chance = returns.values.count(returns.values.max) / returns.size.to_f
    end

    Place = Data.define(:number, :count, :share_pct)
    Year = Data.define(:year, :total, :first, :beat, :return_pct, :holding_pct) # the two returns are medians

    Switch = Data.define(:symbol, :value, :held) do
      def ahead? = value.round > held.round
    end

    # Nil until strategies share an asset over two full years, between the one they start in and the one under way.
    def self.build(singles = SingleAssetResults.build)
      new(singles) if singles.compared.values.any? { |tests| tests.ends_on.year - tests.starts_on.year > 2 }
    end

    def initialize(singles)
      @singles = singles
    end

    delegate :symbols, :templates, :data_through, to: :@singles

    def total = cases.size
    def first = cases.count(&:first?)
    def beat = cases.count(&:beat_holding?)
    def last_third = cases.count(&:last_third?)

    # How many a strategy picked at random each time would have finished first in, on average.
    def by_chance = cases.sum(&:chance)

    # Down to the last one.
    def places
      tally = cases.map(&:place).tally
      (1..cases.map { |one| one.returns.size }.max).map do |number|
        count = tally.fetch(number, 0)
        Place.new(number: number, count: count, share_pct: count * 100.0 / total)
      end
    end

    # Newest first.
    def years
      cases.group_by(&:year).sort.reverse.map do |year, own|
        Year.new(year: year, total: own.size, first: own.count(&:first?), beat: own.count(&:beat_holding?),
                 return_pct: Median.of(own.map(&:return_pct)), holding_pct: Median.of(own.map(&:holding_pct)))
      end
    end

    # The first winners are picked on the year before the first case.
    def first_year = cases.map(&:year).min - 1
    def last_year = cases.map(&:year).max

    # The stake moved each January to the year before's best, next to holding, on the assets with every year.
    def switches
      @switches ||= cases.group_by(&:symbol).filter_map do |symbol, own|
        next if own.size < last_year - first_year

        Switch.new(symbol: symbol, value: compound(own.map(&:return_pct)), held: compound(own.map(&:holding_pct)))
      end
    end

    def switches_ahead = switches.count(&:ahead?)

    private

    def cases
      @cases ||= YearlyReturnsService.call.group_by(&:symbol).flat_map do |symbol, tests|
        comparable = tests.select { |test| comparable_keys(symbol).include?(test.key) }
        years = comparable.flat_map { |test| test.returns.keys }.uniq.sort
        years.each_cons(2).filter_map { |before, year| case_of(comparable, before, year) }
      end
    end

    # Without a test that a failed renewal left on other days than the rest.
    def comparable_keys(symbol)
      @singles.compared[symbol]&.ranked.to_a.map { |row| row.example.template.key }
    end

    def case_of(tests, before, year)
      covering = tests.select { |test| test.returns.key?(before) && test.returns.key?(year) }
      return unless covering.many?

      top = covering.map { |test| test.returns[before] }.max
      Case.new(symbol: covering.first.symbol, year: year, holding_pct: covering.first.holding[year],
               best: covering.select { |test| test.returns[before] == top }.map(&:key),
               returns: covering.to_h { |test| [test.key, test.returns[year]] })
    end

    def compound(returns) = returns.reduce(Backtest::STAKE) { |value, pct| value * (1 + (pct / 100)) }
  end
end
