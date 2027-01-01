# frozen_string_literal: true

# Four AI lists in place of the real file, closes every weekday to Friday, February 27, 2026. GON has no price (the
# 80% left is just enough), TKO goes for $15 cash on December 1, 2025, and the last list has no close after its article.
module AiStockPicksSeed
  def ai_pick_list(key, published_on, weights, **extra)
    AiStockPicks::List.new(key: key, publisher: "Pub #{key}", author: "Ann Writer", chosen_by: "ChatGPT", version: nil,
                           published_on: Date.parse(published_on), own_start: nil, url: "https://example.com/#{key}",
                           continued_at: nil, about: { "en" => "#{key} stocks", "fr" => "actions #{key}" },
                           weights: weights.transform_values(&:to_d), assumed: [], of_two: [], named_as: {}, note: nil,
                           **extra)
  end

  def seed_ai_stock_picks
    stub_const("AiStockPicks::LISTS", [
      ai_pick_list("old", "2024-01-05", { "AAA" => 1, "BBB" => 1 }),
      ai_pick_list("weighted", "2025-01-04", { "AAA" => 4, "GON" => 1 }),
      ai_pick_list("young", "2025-09-01", { "BBB" => 1, "TKO" => 1 }, named_as: { "TKO" => "TK" }),
      ai_pick_list("waiting", "2026-02-27", { "BBB" => 1 })
    ])
    stub_const("AssetTakeover::REGISTRY",
               { "GON" => AssetTakeover.new(symbol: "GON", closed_on: Date.new(2025, 6, 2), cash_per_share: 20),
                 "TKO" => AssetTakeover.new(symbol: "TKO", closed_on: Date.new(2025, 12, 1), cash_per_share: 15) })
    stub_sp500(members: %w[AAA BBB M1 M2 M3])
    stub_const("Sp500::NAMES", { "GON" => "Gone Co" })
    seed_ai_pick_closes
  end

  def seed_ai_pick_closes
    seed_ai_pick("SPY", factory: :etf) { after?(it, "2025-01-02") ? 110 : 100 }
    seed_ai_pick("QQQ", factory: :etf) { after?(it, "2025-01-02") ? 120 : 100 }
    seed_ai_pick("AAA", name: "Aaa Co") { 50 * (after?(it, "2024-07-01") ? 2 : 1) * (after?(it, "2025-07-01") ? 1.5 : 1) }
    seed_ai_pick("BBB", name: "Bbb Co") { after?(it, "2025-10-01") ? 90 : 100 }
    seed_ai_pick("TKO", to: "2025-11-28", name: "Tko Co") { 10 }
    seed_ai_pick("M1") { after?(it, "2025-01-02") ? 200 : 100 }
    seed_ai_pick("M2") { 100 }
    seed_ai_pick("M3") { after?(it, "2025-01-02") ? 50 : 100 }
  end

  def seed_ai_pick(symbol, to: "2026-02-27", **, &) = seed_weekdays(symbol, "2023-12-01", to, **, &)
  def after?(day, date) = day >= Date.parse(date)
end

RSpec.configure do |config|
  config.include AiStockPicksSeed
end
