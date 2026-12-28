# frozen_string_literal: true

module Arena
  # The classic portfolios beside the S&P 500, over the same days.
  class PortfoliosPage
    include CachedRead

    MAX_DAYS_BEHIND = 7 # a renewal that keeps failing leaves an old result, no match for the others any more

    # +parts+ are those of the mix as it was tested, +years+ the returns of its full calendar years, in percent. The
    # S&P 500's has neither +id+ nor +parts+.
    Row = Data.define(:id, :parts, :value, :annual_return_pct, :drop, :years) do
      def portfolio = ClassicPortfolio.find(id)
    end

    def self.build = new.then { |page| page if page.tested.many? }

    def initialize
      newest = Backtest.portfolios.maximum(:data_through)
      @results = Backtest.portfolios.where(data_through: (newest - MAX_DAYS_BEHIND if newest)..)
    end

    def starts_on = ClassicPortfolio::STARTS_ON

    # The last day they all have: they are renewed one after the other.
    def data_through = @data_through ||= @results.minimum(:data_through)

    # The highest final value first, the S&P 500 in its place among them.
    def rows
      @rows ||= cache_read("arena/portfolios", @results.renewal_fingerprint) do
        tests = @results.order(:id).select(:id, :example_key, :strategy_key, :config, :equity, :benchmark).to_a
        market = tests.first(1).map { |test| row(test.benchmark) }
        tested = tests.map { |test| row(test.equity, id: test.example_key, parts: test.portfolio.parts_in(test)) }
        [*tested, *market].sort_by { |row| -row.value }
      end
    end

    def tested = rows.select(&:id)
    def market = rows.find { |row| row.id.nil? }

    def winners = tested.select { |row| row.value > market.value }
    def calmer = tested.select { |row| row.drop > market.drop }
    def best = tested.first
    def calmest = tested.max_by(&:drop)

    # The S&P 500's two worst years since the start.
    def hard_years = market.years.min_by(2, &:last).map(&:first).sort

    def chart_data
      days = series(best).keys
      lines = [best, calmest].uniq.zip([LineChart::AGENT_COLOR, LineChart::EVEN_SPLIT_COLOR]).map do |row, color|
        LineChart.line(row.portfolio.name, series(row).values_at(*days), color: color)
      end
      LineChart.payload(days, [*lines, LineChart.market(series(best, :benchmark).values_at(*days))])
    end

    def chart_options = LineChart.options(LineChart::MONEY, y_axis: { type: "logarithmic" })

    private

    def row(points, id: nil, parts: nil)
      points = shared(points)
      Row.new(id: id, parts: parts, value: points.last.last, annual_return_pct: EquityCurve.annual_return_pct(points),
              drop: EquityCurve.max_drawdown_pct(points), years: EquityCurve.yearly_returns(points).to_a[1...-1].to_h)
    end

    def shared(points) = points.take_while { |day, _value| day <= data_through.iso8601 }

    def series(row, name = :equity) = shared(runs.fetch(row.id).public_send(name)).to_h

    def runs
      @runs ||= @results.where(example_key: [best.id, calmest.id]).select(:id, :example_key, :equity, :benchmark)
                        .index_by(&:example_key)
    end
  end
end
