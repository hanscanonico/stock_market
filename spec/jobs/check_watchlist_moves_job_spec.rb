# frozen_string_literal: true

require "rails_helper"
require "fugit"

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
    expect(mine.map { |item| item.reload.moved_on }).to all(eq(today))
  end

  it "shares no minute with the price alerts, whose requests count towards the same limit" do
    tasks = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)["production"]
    minutes = %w[check_price_alerts check_watchlist_moves].map { |task| Fugit::Cron.parse(tasks.dig(task, "schedule")).minutes }

    expect(minutes.map(&:size)).to eq([12, 12])
    expect(minutes.reduce(:&)).to be_empty
  end
end
