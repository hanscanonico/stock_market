# frozen_string_literal: true

# An S&P 500 of +members+ in place of config/sp500.yml's, with +changes+ given as hashes of Sp500::Change's fields.
module Sp500Stub
  def stub_sp500(members:, changes: [], members_on: nil)
    stub_const("Sp500::MEMBERS", members.sort.freeze)
    stub_const("Sp500::MEMBERS_ON", members_on) if members_on
    stub_const("Sp500::CHANGES", changes.map { Sp500::Change.new(**Sp500::Change.members.index_with(nil), **it) }
                                        .sort_by { [-it.date.jd, it.joined.to_s, it.left.to_s] }.freeze)
  end

  # A close every weekday from +from+ to +to+, the block's for that day.
  def seed_weekdays(symbol, from, to, factory: :stock, name: nil, &close)
    asset = create(factory, symbol: symbol, **{ name: name }.compact)
    seed_asset_values(asset, (Date.parse(from)..Date.parse(to)).select(&:on_weekday?)) { |day, _i| { close: yield(day) } }
  end

  # NEW joins on Monday, January 6, 2025, in place of LEFT: 50 a year before its last close before, 90 on the news,
  # 99 at that close and after. OLD2 rises 20% once it joined, OLD1 doesn't move, SPY gains 2% then 7.8%.
  def seed_sp500_joins
    stub_sp500(members: %w[OLD1 OLD2 NEW SPIN], members_on: Date.new(2026, 3, 1), changes: [
      { date: Date.new(2026, 3, 9), announced: Date.new(2026, 2, 27), joined: "NEXT", left: "OLD1", why: "size",
        source: "https://example.com/next" },
      { date: Date.new(2025, 9, 2), left: "ACQ", why: "bought", source: "https://example.com/acq-out" },
      { date: Date.new(2025, 5, 1), joined: "SPIN", why: "spin_off", added_as: "spin_off", source: "https://example.com/spin" },
      { date: Date.new(2025, 3, 3), joined: "ACQ", why: "size", source: "https://example.com/acq" },
      { date: Date.new(2025, 1, 6), announced: Date.new(2024, 12, 20), joined: "NEW", left: "LEFT", why: "size",
        source: "https://example.com/new" }
    ])
    seed_weekdays("SPY", "2023-12-01", "2026-02-27", factory: :etf) do |day|
      if day <= Date.new(2024, 12, 20)
        100
      else
        day <= Date.new(2025, 1, 3) ? 102 : 110
      end
    end
    seed_weekdays("NEW", "2023-12-01", "2026-02-27", name: "New Co") do |day|
      if day < Date.new(2024, 7, 1) then 50
      elsif day <= Date.new(2024, 12, 20) then 90
      else 99
      end
    end
    seed_weekdays("OLD1", "2023-12-01", "2026-02-27", name: "Old One") { 100 }
    seed_weekdays("OLD2", "2023-12-01", "2026-02-27", name: "Old Two") { |day| day <= Date.new(2025, 1, 3) ? 100 : 120 }
    seed_weekdays("LEFT", "2023-12-01", "2025-01-03", name: "Left Co") { 100 }
    create(:stock, symbol: "NEXT", name: "Next Co")
  end
end

RSpec.configure do |config|
  config.include Sp500Stub
end
