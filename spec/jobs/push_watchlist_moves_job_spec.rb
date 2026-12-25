# frozen_string_literal: true

require "rails_helper"

RSpec.describe PushWatchlistMovesJob do
  include ActiveJob::TestHelper

  let(:user) { create(:user, watchlist_move_percent: 5) }

  before { create(:push_subscription, user: user) }

  def move(symbol, change: 6.2, watched: true)
    asset = create(:stock, symbol: symbol, currency: "USD")
    create(:watchlist_item, user: user, asset: asset) if watched
    { asset_id: asset.id, price: 183.2, change: change, at: Time.utc(2026, 12, 23, 17).in_time_zone("America/New_York") }
  end

  def told(moves)
    described_class.perform_now(user, moves)
    job = enqueued_jobs.find { |queued| queued["job_class"] == "PushNotificationJob" }
    ActiveJob::Arguments.deserialize(job["arguments"]).last if job
  end

  it "tells a move with its price, and opens the asset's page" do
    expect(told([move("NVDA")])).to eq(title: "NVDA: +6.20% since the last close", path: "/instruments/NVDA",
                                       body: "$183.20 on Dec 23, 2026, 12:00 PM in New York")
  end

  it "sums up several, in the language of the account, and opens the watchlist" do
    user.update!(locale: "fr")

    expect(told(%w[A B C D].map { |symbol| move(symbol, change: -5.0) }))
      .to eq(title: "4 fortes variations parmi vos favoris\u00a0: A, B, C…", path: "/watchlist",
             body: %w[A B C].map { |symbol| "#{symbol}\u00a0: -5,00\u00a0%" }.join("\n"))
  end

  it "says nothing of an asset taken off the list, nor once the emails are off", :aggregate_failures do
    expect(told([move("KO", watched: false)])).to be_nil

    listed = [move("PEP")]
    user.update!(watchlist_move_percent: nil)
    expect(told(listed)).to be_nil
  end
end
