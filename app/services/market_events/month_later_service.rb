# frozen_string_literal: true

module MarketEvents
  # How often an asset was higher a month after each move that is a question of the index, and after any day.
  # All of them take many seconds to work out: MarketStatisticsPrewarmJob does, and the page reads what was kept.
  class MonthLaterService
    include Callable
    include CachedRead

    # +share+ is nil under AnswerService::FEWEST_CASES.
    Cell = Data.define(:count, :share)
    Result = Data.define(:any, :cells)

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

    def compute
      answers = MarketEvent::COMPARED.index_by(&:slug)
                                     .transform_values { AnswerService.call(asset: @asset, event: it) }.compact
      return if answers.empty?

      Result.new(any: month(answers.values.first).any.rise_share, cells: answers.transform_values { cell(it) })
    end

    def cell(answer)
      row = month(answer)
      return Cell.new(count: answer.cases.size, share: nil) unless row.enough?

      Cell.new(count: row.cases.total, share: row.cases.rise_share)
    end

    def month(answer) = answer.rows.find { it.horizon == :month }
  end
end
