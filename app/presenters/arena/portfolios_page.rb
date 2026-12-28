# frozen_string_literal: true

module Arena
  # The classic portfolios beside the S&P 500, over the same days.
  class PortfoliosPage
    include CachedRead

    # +years+ are the returns of its full calendar years, in percent. The S&P 500's has no +id+.
    Row = Data.define(:id, :value, :annual_return_pct, :drop, :years) do
      def portfolio = ClassicPortfolio.find(id)
    end

    def self.build = new.then { |page| page if page.tested.many? }

    def initialize
      @results = Backtest.portfolios
    end

    def starts_on = ClassicPortfolio::STARTS_ON
    def data_through = @data_through ||= @results.maximum(:data_through)

    # The highest final value first, the S&P 500 in its place among them.
    def rows
      @rows ||= cache_read("arena/portfolios", @results.renewal_fingerprint) do
        tests = @results.order(:data_through, :id).select(:id, :example_key, :equity, :benchmark).to_a
        market = tests.last(1).map { |test| row(nil, test.benchmark) }
        [*tests.map { |test| row(test.example_key, test.equity) }, *market].sort_by { |row| -row.value }
      end
    end

    def tested = rows.select(&:id)
    def market = rows.find { |row| row.id.nil? }

    def winners = tested.select { |row| row.value > market.value }
    def calmer = tested.select { |row| row.drop > market.drop }
    def best = tested.max_by(&:value)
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

    def row(id, points)
      Row.new(id: id, value: points.last.last, annual_return_pct: EquityCurve.annual_return_pct(points),
              drop: EquityCurve.max_drawdown_pct(points), years: EquityCurve.yearly_returns(points).to_a[1...-1].to_h)
    end

    def series(row, name = :equity) = runs.fetch(row.id).public_send(name).to_h

    def runs
      @runs ||= @results.where(example_key: [best.id, calmest.id]).select(:id, :example_key, :equity, :benchmark)
                        .index_by(&:example_key)
    end
  end
end
