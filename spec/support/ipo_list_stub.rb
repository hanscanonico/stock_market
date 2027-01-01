# frozen_string_literal: true

# Small lists in place of config/ipos.yml: { symbol => { first_day:, offer:, listed_as: } }.
module IpoListStub
  def stub_ipo_list(entries)
    stub_const("IpoList::ENTRIES", entries.to_h do |symbol, entry|
      [symbol, IpoList::Entry.new(symbol: symbol, first_day: Date.parse(entry.fetch(:first_day)), offer: entry[:offer]&.to_d,
                                  listed_as: entry[:listed_as], returned: entry[:returned],
                                  source: "https://example.com/#{symbol}")]
    end)
  end

  # The fund and four stocks: two earlier ones, the featured one and a newer one; +also+ lists more, without bars.
  def seed_ipo_market(listed_as: nil, also: {})
    stub_ipo_list({ "OLD" => { first_day: "2026-01-05", offer: "10", listed_as: listed_as, returned: "buyout" },
                    "MID" => { first_day: "2026-01-06" },
                    "SPCX" => { first_day: "2026-01-12", offer: "135" }, "ANT" => { first_day: "2026-02-02", offer: "83" },
                    **also })
    seed_sessions("SPY", "2026-01-01", Array.new(40) { 100 + it }, factory: :etf)
    seed_sessions("OLD", "2026-01-05", Array.new(25) { 10 + it }, name: "Old Co")
    seed_sessions("MID", "2026-01-06", Array.new(24) { 10 - (it * 0.1) }, name: "Mid Co")
    seed_sessions("SPCX", "2026-01-12", Array.new(20) { 100 + it }, name: "Space Exploration Technologies Corp.")
    seed_sessions("ANT", "2026-02-02", [50, 60, 55, 70, 66], name: "Anthropic PBC")
  end

  # One bar a weekday from +from+: a close each, or { close:, dividends:, stock_splits: }.
  def seed_sessions(symbol, from, bars, factory: :stock, name: nil)
    asset = Asset.find_by(symbol: symbol) || create(factory, symbol: symbol, **{ name: name }.compact)
    days = (Date.parse(from)..).lazy.select(&:on_weekday?).first(bars.size)
    seed_asset_values(asset, days) do |_day, i|
      bar = bars[i].is_a?(Hash) ? bars[i] : { close: bars[i] }
      { open: bar[:close], **bar }
    end
  end
end

RSpec.configure do |config|
  config.include IpoListStub
end
