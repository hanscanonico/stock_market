# frozen_string_literal: true

require "rails_helper"

RSpec.describe "robots.txt" do
  it "gives crawlers the current rules, kept for an hour at most", :aggregate_failures do
    get "/robots.txt", headers: { "User-Agent" => "Mozilla/5.0 (compatible; bingbot/2.0)" }

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("text/plain")
    expect(response.body).to include("User-agent: *", "Disallow: /admin/", "Sitemap: https://vantage-ledger.com/sitemap.xml")
    expect(response.headers["Cache-Control"]).to eq("max-age=3600, public")
  end

  # Each instrument fills the form in its own way, times every strategy and two languages.
  it "keeps crawlers to the empty backtest form in both languages", :aggregate_failures do
    get "/robots.txt"
    blocked = response.body.scan(/^Disallow: (.+)$/).flatten

    [new_arena_backtest_path, new_arena_backtest_path(locale: :fr)].each do |form|
      expect(blocked).to include("#{form}?")
      expect(blocked).not_to include(form)
    end
  end

  # A crawler that runs the page's script would use up the requests kept for visitors.
  it "keeps crawlers off the live prices, in both languages" do
    get "/robots.txt"

    expect(response.body.scan(/^Disallow: (.+)$/).flatten)
      .to include(live_quote_instrument_path("*"), live_quote_instrument_path("*", locale: :fr),
                  live_markets_path, live_markets_path(locale: :fr), live_prices_path, live_prices_path(locale: :fr),
                  live_movers_path, live_movers_path(locale: :fr), live_indexes_path, live_indexes_path(locale: :fr),
                  live_header_path, live_header_path(locale: :fr),
                  live_statistics_path, live_statistics_path(locale: :fr),
                  live_snapshot_path, live_snapshot_path(locale: :fr), "/live-record-days", "/fr/live-record-days",
                  live_simulation_path, live_simulation_path(locale: :fr),
                  live_alerts_path, live_alerts_path(locale: :fr),
                  live_screen_path, live_screen_path(locale: :fr),
                  live_ready_screens_path, live_ready_screens_path(locale: :fr),
                  live_signals_path, live_signals_path(locale: :fr),
                  live_current_markets_path, live_current_markets_path(locale: :fr))
  end

  it "has no copy under public/, which would answer first" do
    expect(Rails.public_path.join("robots.txt")).not_to exist
  end
end
