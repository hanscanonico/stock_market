# frozen_string_literal: true

module Assistant
  class GetPerformance < Tool
    include Dates

    MOST = 5

    tool_name "get_performance"
    title "How assets did over a past period"
    description "How one to five assets did between two dates, however old: change from the first close to the last, " \
                "rate a year, largest fall, volatility, highest and lowest close, best and worst day. Then each " \
                "calendar year, and month for up to two years, from the last close before it. For a day alone, " \
                "give it twice."
    takes({ symbols: { type: "array", minItems: 1, maxItems: MOST, items: SYMBOL },
            from: { **DATE, description: "The change starts from the close of this day, or the last one before it: " \
                                         "for all of 2022, 2021-12-31. Our oldest close unless given" },
            to: { **DATE, description: "Today unless given" } }, required: ["symbols"])
    annotations(**READS)

    def answer(symbols:, from: nil, to: nil)
      period = { from: (date(from) if from), to: to ? date(to) : Date.current }
      refuse_reversed(*period.values)
      assets, missing = assets_among(symbols)
      { assets: assets.map { |asset| figures(asset, **period) }, unknown_symbols: missing.presence,
        note: (I18n.t("assistant.adjusted_closes") if assets.any?(&:traded_by_ticker?)) }.compact
    end

    private

    def figures(asset, from:, to:)
      past = Assets::PastPerformanceService.call(asset: asset, from: from, to: to)
      return { **AssetFacts.identity(asset), note: without_closes(asset) } unless past

      late = from && past.first.first > from
      { **AssetFacts.identity(asset), **PerformanceFacts.new(asset, past).to_h,
        note: (I18n.t("assistant.starts_late", date: past.first.first.iso8601) if late) }.compact
    end

    def without_closes(asset)
      first, last = asset.asset_values.pick(Arel.sql("MIN(date)"), Arel.sql("MAX(date)"))
      return I18n.t("assistant.no_closes") unless first

      I18n.t("assistant.no_closes_then", first: first.iso8601, last: last.iso8601)
    end
  end
end
