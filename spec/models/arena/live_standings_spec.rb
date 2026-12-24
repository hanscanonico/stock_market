# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::LiveStandings do
  include ActiveJob::TestHelper

  include_context "with live quotes"
  include_context "with a board under way"

  let(:live) { described_class.new([bold, steady]) }

  def returns = live.standings.transform_values { |standing| standing.return_pct.to_f }

  it "values the rounds and the S&P 500 at their newest prices", :aggregate_failures do
    publish_board

    expect(returns).to eq(bold.id => 20.0, steady.id => -1.0)
    expect(live.standings[bold.id].benchmark_return_pct).to eq(1.0)
    expect(live.newest_at.strftime("%F %H:%M %Z")).to eq("2026-12-23 12:00 EST")
  end

  it "knows nothing until every price is there", :aggregate_failures do
    publish(live_quote("SPY", price: 505.0, previous_close: 510.0), live_quote("BOLD", price: 120.0, previous_close: 101.0))

    expect(live).to have_attributes(known?: false, awaited?: true, standings: {}, next_update: 1)
    expect(live.stale_symbols).to eq(["STDY"])
  end

  it "leaves an instrument that the source doesn't know at its last close" do
    publish(live_quote("SPY", price: 505.0, previous_close: 510.0), live_quote("BOLD", price: 120.0, previous_close: 101.0),
            asked: %w[SPY BOLD STDY])

    expect(returns).to eq(bold.id => 20.0, steady.id => 4.0)
  end

  it "doesn't mix current prices and closes while the source is left alone", :aggregate_failures do
    publish(live_quote("SPY", price: 505.0, previous_close: 510.0))
    LiveQuotes::Board.pause(1.minute)

    expect(live).to have_attributes(known?: false, awaited?: false, standings: {})
  end

  it "leaves a share that split today at its last close" do
    publish_board
    publish(live_quote("BOLD", price: 12.0, previous_close: 10.1, at: 1.second.from_now))

    expect(returns).to eq(bold.id => 1.0, steady.id => -1.0)
  end

  it "keeps the rate of the last close for a price in another currency" do
    rate = create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
    seed_asset_values(rate, [tuesday]) { { close: 1.2 } }
    bold_stock.update!(currency: "EUR")
    publish_board

    expect(returns[bold.id]).to eq(44.0)
  end

  it "doesn't give a newer price to a holding whose close can't be trusted" do
    bold_stock.asset_values.find_by!(date: tuesday).update!(close: 2000)
    bold_stock.refresh_price_cache!
    publish_board(bold: 2100.0)

    expect(returns[bold.id]).to eq(0.0)
  end

  it "takes the closes back once the session is stored" do
    publish_board
    [bold_stock, steady_stock, spy].zip([130, 90, 505]) do |asset, close|
      seed_asset_values(asset, [tuesday + 1]) { { close: close } }
      asset.refresh_price_cache!
    end

    expect(described_class.new([bold, steady]).standings.transform_values { |standing| standing.return_pct.to_f })
      .to eq(bold.id => 30.0, steady.id => -10.0)
  end

  it "doesn't count what comes after a round's last day", :aggregate_failures do
    publish_board
    bold.update!(ends_on: tuesday)

    expect(described_class.new([bold, steady]).standings.keys).to eq([steady.id])
    expect(described_class.new([bold])).to have_attributes(known?: false, awaited?: false, stale_symbols: [], next_update: 300)
  end

  it "asks once a minute while a market is open, and less often otherwise" do
    publish_board
    open = live.next_update
    travel_to(Time.utc(2026, 12, 24, 1))
    closed = { opens_at: 10.hours.ago, closes_at: 4.hours.ago, at: 4.hours.ago }
    publish(*%w[BOLD STDY SPY].map { |symbol| live_quote(symbol, **closed) })

    expect([open, described_class.new([bold, steady]).next_update]).to eq([60, 300])
  end

  it "reads one price and no holding for a page opened with no price at hand" do
    statements = []
    count = ->(*, payload) { statements << payload[:sql] unless payload[:name] == "SCHEMA" }
    ActiveSupport::Notifications.subscribed(count, "sql.active_record") { live.known? }

    expect(statements.grep(/arena_positions|asset_values/)).to be_empty
  end
end
