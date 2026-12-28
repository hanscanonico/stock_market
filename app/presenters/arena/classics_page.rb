# frozen_string_literal: true

module Arena
  # The well-known strategies of one kind, such as Arena::ClassicPortfolio, beside the S&P 500 over the same days.
  class ClassicsPage
    include CachedRead

    MAX_DAYS_BEHIND = 7 # a renewal that keeps failing leaves an old result, no match for the others any more

    # +config+ is what the strategy was tested with, +later+ the least and the most it made from a few later first days,
    # and +years+ the returns of its full calendar years, in percent. The S&P 500 only has the figures.
    Row = Data.define(:id, :config, :later, :value, :annual_return_pct, :drop, :years) do
      def classic = Classic.find(id)
      def recipe = classic.recipe_in(config)
      def luck = later.last.fdiv(later.first)
    end

    def self.build(kind) = new(kind).then { |page| page if page.tested.many? }

    def initialize(kind)
      @kind = kind
      stored = Backtest.classics(kind)
      newest = stored.maximum(:data_through)
      @results = stored.where(data_through: (newest - MAX_DAYS_BEHIND if newest)..)
    end

    delegate :guides, :section, :strategy_key, to: :@kind

    def starts_on = Classic::STARTS_ON

    # The pages of the other kinds, once they have something to compare.
    def other_studies = (Classic.kinds - [@kind]).select { |other| ClassicsPage.build(other) }.map(&:section)

    # The last day they all have: they are renewed one after the other.
    def data_through = @data_through ||= @results.minimum(:data_through)

    # The highest final value first, the S&P 500 in its place among them.
    def rows
      @rows ||= cache_read("arena/classics/#{section}", fingerprint) do
        tested = @results.select(:id, :example_key, :config, :equity, :late_starts).map do |test|
          row(test.equity, id: test.example_key, config: test.config, late_starts: test.late_starts)
        end
        index = @results.order(:id).pick(:benchmark)
        [*tested, *(row(index) if index)].sort_by { |row| -row.value }
      end
    end

    def tested = rows.select(&:id)
    def market = rows.find { |row| row.id.nil? }

    def winners = tested.select { |row| row.value > market.value }
    def calmer = tested.select { |row| row.drop > market.drop }
    def best = tested.first
    def calmest = tested.max_by(&:drop)

    # The one whose result owes the most to its first day. Nil for the mixes, which have no choice to make on another.
    def luckiest = tested.select(&:later).max_by(&:luck)

    # The S&P 500's two worst years since the start.
    def hard_years = market.years.min_by(2, &:last).map(&:first).sort

    def chart_data
      days, market, *curves = chart_series
      lines = drawn.zip(curves, [LineChart::AGENT_COLOR, LineChart::EVEN_SPLIT_COLOR]).map do |row, curve, color|
        LineChart.line(row.classic.name, curve, color: color)
      end
      LineChart.payload(days, [*lines, LineChart.market(market)])
    end

    def chart_options = LineChart.options(LineChart::MONEY, y_axis: { type: "logarithmic" })

    private

    def row(points, id: nil, config: nil, late_starts: [])
      points = shared(points)
      Row.new(id: id, config: config, later: late_starts.map(&:last).minmax.compact.presence, value: points.last.last,
              annual_return_pct: EquityCurve.annual_return_pct(points), drop: EquityCurve.max_drawdown_pct(points),
              years: EquityCurve.yearly_returns(points).to_a[1...-1].to_h)
    end

    def shared(points) = points.take_while { |day, _value| day <= data_through.iso8601 }

    def fingerprint = @fingerprint ||= @results.renewal_fingerprint
    def drawn = [best, calmest].uniq

    # The days, then a value for each: of the S&P 500 and of each row drawn. Kept, as the tests are long to read.
    def chart_series
      cache_read("arena/classics/#{section}/chart", fingerprint) do
        tests = @results.where(example_key: drawn.map(&:id)).select(:id, :example_key, :equity, :benchmark)
                        .index_by(&:example_key).values_at(*drawn.map(&:id))
        lines = [tests.first.benchmark, *tests.map(&:equity)].map { |points| shared(points).to_h }
        days = lines.second.keys
        [days, *lines.map { |line| line.values_at(*days) }]
      end
    end
  end
end
