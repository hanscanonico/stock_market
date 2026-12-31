# frozen_string_literal: true

module Arena
  # The ready-made strategies ranked over the assets that all of them were tested on, each asset counting the same.
  class BestStrategyPage
    MIN_ASSETS = 3
    TOP = 3
    MOST = 0.75 # of the assets: a new strategy waits until it has been tested on that many
    INVESTED_GAP = 10 # points between both ends of the ranking, or the time invested explains nothing

    # A strategy's Assets::StrategyTests row on one asset, its place there and holding's row.
    Entry = Data.define(:symbol, :place, :test, :holding) do
      def beat_holding? = test.value > holding.value
    end

    # A strategy over the assets; every figure is a median.
    Row = Data.define(:template, :entries) do
      def total = entries.size
      def average_place = entries.sum(&:place) / total.to_f
      def in_top = entries.count { |entry| entry.place <= TOP }
      def beat = entries.count(&:beat_holding?)

      def annual_return_pct = Median.of(tests.filter_map(&:annual_return_pct))
      def drop_pct = Median.of(tests.filter_map(&:drop))
      def invested_pct = Median.of(tests.filter_map(&:invested_pct))
      def win_rate_pct = Median.of(tests.filter_map(&:record).select(&:enough?).map(&:win_rate_pct))

      # On the same average place, the higher return comes first.
      def order = [average_place, -annual_return_pct.to_f]

      private

      def tests = entries.map(&:test)
    end

    # Nil until enough strategies were tested on enough assets.
    def self.build(singles = SingleAssetResults.build)
      page = new(singles)
      page if page.assets_count >= MIN_ASSETS && page.rows.size > TOP
    end

    def initialize(singles)
      @singles = singles
    end

    delegate :starts_on, :data_through, to: :@singles

    def assets_count = entries.size
    def rows = @rows ||= templates.map { |template| row(template) }.sort_by(&:order)
    def best = rows.first

    # What simply holding made and lost, on the median asset.
    def holding_annual_return_pct = Median.of(holdings.filter_map(&:annual_return_pct))
    def holding_drop_pct = Median.of(holdings.filter_map(&:drop))

    # { template => return }, in the order of the ranking.
    def annual_returns = rows.to_h { |row| [row.template, row.annual_return_pct] }

    # Nil for tests of less than a year, which have no return per year.
    def return_bars
      returns = [holding_annual_return_pct, *annual_returns.values]
      Charts::Bars.new(returns) if returns.all?
    end

    # The time invested of the first three and of the last three; nil unless the first ones lead by far.
    def invested_shares
      return if rows.size < TOP * 2

      first, last = [rows.first(TOP), rows.last(TOP)].map { |group| Median.of(group.filter_map(&:invested_pct)) }
      { first: first, last: last } if first && last && first - last >= INVESTED_GAP
    end

    # Whether staying in the market explains the order: the assets rose and the first ones held them longer.
    def rewarded_time? = invested_shares.present? && holding_annual_return_pct.to_f.positive?

    # The best strategy on each asset.
    def winners = entries.values.map { |own| own.min_by(&:place) }

    private

    def templates
      @templates ||= @singles.templates.select do |template|
        compared.values.count { |tests| tests.rank_of(template) } >= compared.size * MOST
      end
    end

    # { symbol => an entry per strategy }, for the assets with a comparable test of each.
    def entries
      @entries ||= compared.filter_map do |symbol, tests|
        own = tests.ranked.select { |test| templates.include?(test.example.template) }
        [symbol, places(symbol, own, tests.holding)] if own.any? && own.size == templates.size
      end.to_h
    end

    # Strategies that ended level share the better place.
    def places(symbol, tests, holding)
      tests.map do |test|
        place = tests.count { |other| other.value > test.value } + 1
        Entry.new(symbol: symbol, place: place, test: test, holding: holding)
      end
    end

    def row(template)
      own = entries.values.map { |all| all.find { |entry| entry.test.example.template == template } }
      Row.new(template: template, entries: own)
    end

    # In the order of the assets.
    def compared = @compared ||= @singles.compared.slice(*Example::ASSETS)
    def holdings = entries.values.map { |own| own.first.holding }
  end
end
