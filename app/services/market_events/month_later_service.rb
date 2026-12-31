# frozen_string_literal: true

module MarketEvents
  # How often an asset was higher a month after each move that the index compares, and after any day.
  # All of them take many seconds to work out: MarketStatisticsPrewarmJob does, and the page reads what was kept.
  class MonthLaterService
    include Callable
    include CachedRead

    # +share+ and +any+, that of any day, are nil under AnswerService::FEWEST_CASES.
    Cell = Data.define(:count, :share, :any)

    def self.kept(...) = new(...).kept

    def initialize(asset:)
      @asset = asset
    end

    def call
      cache_read(NAMESPACE, fingerprint, *slugs) { compute }
    end

    def kept
      read_entry(cache_read_key(NAMESPACE, fingerprint, slugs)) if fingerprint
    end

    NAMESPACE = "market_events/month_later"
    private_constant :NAMESPACE

    private

    def fingerprint = @asset.cache_fingerprint
    def slugs = MarketEvent::COMPARED.map(&:slug)

    # The cell of each move, by its slug.
    def compute
      MarketEvent::COMPARED.index_by(&:slug)
                           .transform_values { AnswerService.call(asset: @asset, event: it) }.compact
                           .transform_values { cell(it) }.presence
    end

    def cell(answer)
      month = answer.rows.find { it.horizon == :month }
      return Cell.new(count: answer.cases.size, share: nil, any: nil) unless month.enough?

      Cell.new(count: month.cases.total, share: month.cases.rise_share, any: month.any.rise_share)
    end
  end
end
