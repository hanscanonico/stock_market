# frozen_string_literal: true

module Assets
  # The months when an asset fell hard, what others did in the same months, and how closely each one follows it.
  class FallingMonthsService
    include Callable
    include ArticleDataQueries

    FALL = -5
    # No month since 2004 ended more than 3 days after its last close: an earlier one means that prices are missing.
    MONTH_END_DAYS = 3

    Fall = Data.define(:month, :changes)
    Result = Data.define(:last_month, :falls, :correlations)

    def initialize(symbol:, others:, since:, years:)
      @symbol = symbol
      @others = others
      @since = since
      @years = years
    end

    def call
      assets = find_assets([@symbol, *@others])
      cached("falling_months", assets, @symbol, @others, @since, @years) { compute(assets) }
    end

    private

    def compute(assets)
      closes = assets.to_h { |asset| [asset.symbol, month_closes(asset)] }
      changes = closes.transform_values { |by_month| monthly_changes(by_month) }
      # Only the asset's own price in a later month proves that none is missing at the end of a month.
      reference = changes.fetch(@symbol, {}).except(closes[@symbol]&.keys&.last)
      return if reference.empty?

      last_month = reference.keys.max
      correlations = @others.index_with { |symbol| correlations(reference, changes.fetch(symbol, {}), last_month) }
      Result.new(last_month: last_month, falls: falls(reference, changes), correlations: correlations)
    end

    def month_closes(asset)
      bars = closes_between(asset, @since << 1, Date.current)
      bars.to_h { |date, close| [date.beginning_of_month, [date, close]] }
    end

    def monthly_changes(closes)
      ended = closes.select { |month, (date, _)| month.end_of_month - date <= MONTH_END_DAYS }.transform_values(&:last)
      growth = ended.filter_map { |month, close| [month, close / ended[month << 1]] if ended.key?(month << 1) }.to_h
      growth.transform_values { |ratio| (ratio - 1) * 100 }
    end

    def falls(reference, changes)
      months = reference.select { |_, change| change <= FALL }.keys
      months.map { |month| Fall.new(month: month, changes: changes.transform_values { |by_month| by_month[month] }) }
    end

    def correlations(reference, other, last_month)
      @years.index_with do |years|
        months = Array.new(12 * years) { |ago| last_month << ago }
        correlation(reference.values_at(*months), other.values_at(*months))
      end
    end

    def correlation(first, second)
      return if [*first, *second].any?(&:nil?)

      first, second = [first, second].map { |values| deviations(values) }
      spread = Math.sqrt(first.sum { |value| value**2 } * second.sum { |value| value**2 })
      first.zip(second).sum { |one, other| one * other } / spread if spread.positive?
    end

    def deviations(values)
      mean = values.sum / values.size
      values.map { |value| value - mean }
    end
  end
end
