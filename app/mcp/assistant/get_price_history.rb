# frozen_string_literal: true

module Assistant
  class GetPriceHistory < Tool
    # We share what we work out from prices, not the prices in bulk (ADR 0035).
    LONGEST = 1.year
    USUAL = 3.months

    DATE = { type: "string", description: "A date such as 2026-03-31" }.freeze

    tool_name "get_price_history"
    title "Daily closes of an asset"
    description "The daily closes of one asset, as [date, close], over the last three months or between two dates. " \
                "They go back one year at most: for longer periods, get_asset has the returns."
    input_schema(properties: { symbol: SYMBOL, from: DATE, to: DATE }, required: ["symbol"])
    annotations(**READS)

    def answer(symbol:, from: nil, to: nil)
      asset = asset_named(symbol)
      last = to ? date(to) : Date.current
      first = from ? date(from) : last - USUAL
      return too_old if last < oldest

      { symbol: asset.symbol, name: asset.processed_name, **AssetFacts.unit(asset), from: [first, oldest].max, to: last,
        note: (too_old if first < oldest), closes: closes(asset, [first, oldest].max, last) }.compact
    end

    private

    def oldest = LONGEST.ago.to_date
    def too_old = I18n.t("assistant.oldest_close", date: oldest.iso8601)

    def closes(asset, first, last)
      bars = asset.asset_values.by_date_range(first, last).pluck(:date, :close)
      bars.map { |date, close| [date, AssetFacts.figure(close)] }
    end

    def date(typed)
      Date.iso8601(typed)
    rescue Date::Error
      raise Refusal, I18n.t("assistant.not_a_date", typed: typed, example: Date.current.iso8601)
    end
  end
end
