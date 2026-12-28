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

    attr_reader :kind

    def initialize(kind)
      @kind = kind
      stored = Backtest.classics(kind)
      newest = stored.maximum(:data_through)
      @results = stored.where(data_through: (newest - MAX_DAYS_BEHIND if newest)..)
    end

    delegate :guides, to: :kind

    def section = kind::SECTION
    def strategy_key = kind::STRATEGY
    def starts_on = Classic::STARTS_ON

    # The pages of the other kinds, once they have something to compare.
    def other_studies = Studies.names & (Classic.kinds - [kind]).map { |other| other::SECTION }

    # The last day they all have: they are renewed one after the other.
    def data_through = @data_through ||= @results.minimum(:data_through)

    # The highest final value first, the S&P 500 in its place among them.
    def rows
      @rows ||= cache_read("arena/classics/#{section}", @results.renewal_fingerprint) do
        tests = @results.order(:id).select(:id, :example_key, :config, :equity, :benchmark, :late_starts).to_a
        market = tests.first(1).map { |test| row(test.benchmark) }
        tested = tests.map do |test|
          row(test.equity, id: test.example_key, config: test.config, late_starts: test.late_starts)
        end
        [*tested, *market].sort_by { |row| -row.value }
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
      days = series(best).keys
      lines = [best, calmest].uniq.zip([LineChart::AGENT_COLOR, LineChart::EVEN_SPLIT_COLOR]).map do |row, color|
        LineChart.line(row.classic.name, series(row).values_at(*days), color: color)
      end
      LineChart.payload(days, [*lines, LineChart.market(series(best, :benchmark).values_at(*days))])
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

    def series(row, name = :equity) = shared(runs.fetch(row.id).public_send(name)).to_h

    def runs
      @runs ||= @results.where(example_key: [best.id, calmest.id]).select(:id, :example_key, :equity, :benchmark)
                        .index_by(&:example_key)
    end
  end
end
