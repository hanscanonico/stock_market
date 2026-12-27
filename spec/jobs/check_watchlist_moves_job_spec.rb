# frozen_string_literal: true

require "rails_helper"

RSpec.describe CheckWatchlistMovesJob do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:today) { Date.new(2026, 12, 23) }
  let(:users) { create_list(:user, 2, watchlist_move_percent: 5) }
  let(:stocks) { %w[AAPL MSFT].map { |symbol| create(:stock, symbol: symbol, currency: "USD") } }

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    stocks.each { |stock| seed_asset_values(stock, [today - 1]) { { close: 100 } } }
    publish(live_quote("AAPL", price: 107.5), live_quote("MSFT", price: 90.0))
  end

  def told(stock, price, change)
    { asset_id: stock.id, price: price, change: change, at: Time.current.in_time_zone("America/New_York") }
  end

  it "sends one email a user, with all their moves, once", :aggregate_failures do
    mine = stocks.map { |stock| create(:watchlist_item, user: users.first, asset: stock) }
    create(:watchlist_item, user: users.last, asset: stocks.last)

    expect { 2.times { described_class.perform_now } }
      .to have_enqueued_mail(WatchlistMailer, :moves)
      .with(users.first, [told(stocks.first, 107.5, 7.5), told(stocks.last, 90.0, -10.0)]).once
      .and have_enqueued_mail(WatchlistMailer, :moves).with(users.last, [told(stocks.last, 90.0, -10.0)]).once
      .and have_enqueued_job(PushWatchlistMovesJob).with(users.last, [told(stocks.last, 90.0, -10.0)]).once
    expect(mine.map { |item| item.reload.moved_on }).to all(eq(today))
  end

  it "tells a future's weekend gap once, though Monday's session starts on Sunday evening", :aggregate_failures do
    gold = create(:commodity, symbol: "GC=F", currency: "USD", current_price: 100, current_price_date: Date.new(2026, 12, 25))
    item = create(:watchlist_item, user: users.first, asset: gold)
    check = lambda do |time, opening|
      travel_to(time)
      publish(live_quote("GC=F", price: 106.0, opens_at: opening, closes_at: Time.utc(2026, 12, 29, 5)))
      described_class.perform_now
    end

    expect { check.call(Time.utc(2026, 12, 27, 23, 30), Time.utc(2026, 12, 27, 23)) }.to have_enqueued_mail(WatchlistMailer, :moves).once
    expect { check.call(Time.utc(2026, 12, 28, 15), Time.utc(2026, 12, 28, 5)) }.not_to have_enqueued_mail(WatchlistMailer, :moves)
    expect(item.reload.moved_on).to eq(Date.new(2026, 12, 28))
  end

  it "waits for the run before it, or both would send the same moves" do
    expect(described_class.concurrency_limit).to eq(1)
    expect(described_class.new.concurrency_key).to eq("CheckWatchlistMovesJob/watchlist_moves")
  end
end
