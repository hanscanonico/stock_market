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

  it "waits for the run before it, or both would send the same moves" do
    expect(described_class.concurrency_limit).to eq(1)
    expect(described_class.new.concurrency_key).to eq("CheckWatchlistMovesJob/watchlist_moves")
  end
end
