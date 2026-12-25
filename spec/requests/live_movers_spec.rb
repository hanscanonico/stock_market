# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The market's movers of the day" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  # A Wednesday, at 3:24 PM in New York.
  let(:now) { Time.utc(2026, 12, 23, 20, 24) }

  before do
    travel_to now
    seed_asset_values(create(:stock, symbol: "NVDA", name: "Nvidia"), [Date.new(2026, 12, 21), Date.new(2026, 12, 22)]) { |_, i| { close: 100.0 + i } }
  end

  def publish_movers(**) = LiveQuotes::MoversBoard.write(market_movers(**))
  def page = response.parsed_body
  def texts(place) = page.css(place).map { |found| found.text.squish }

  def poll(path = "/live-movers")
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html" }
  end

  it "announces the next session until it starts, even without movers of the day", :aggregate_failures do
    travel_to Time.utc(2026, 12, 26, 15)
    get "/movers"
    expect(texts("#live_movers p").first).to eq("The next regular session in New York opens on Monday, December 28 at 9:30 AM.")

    travel_to Time.utc(2026, 12, 28, 16)
    get "/movers"
    expect(page.at_css("#live_movers").text).not_to include("regular session")
  end

  context "with a session that isn't stored yet" do
    before do
      publish_movers(gainers: [market_mover("SA", price: 24.65, change_percent: 14.5446)], losers: [market_mover("WIX", change_percent: -6.739)],
                     most_traded: [market_mover("NVDA", price: 140.81, change_percent: 4.36, volume: 196_558_036)])
    end

    it "shows them above our own closes, with their time", :aggregate_failures do
      get "/movers"

      expect(texts("#live_movers p").first).to eq("Live · Dec 23, 2026, 3:24 PM in New York Pause updates Keep screen on")
      expect(texts("#today-gainers tbody tr")).to eq(["SA SA Inc. $24.65 +14.54%"])
      expect(texts("#today-losers tbody tr")).to eq(["WIX WIX Inc. $10.00 -6.74%"])
      expect(texts("#today-most-traded tbody tr")).to eq(["NVDA NVDA Inc. $140.81 197M shares +4.36%"])
      expect(texts("#gainers tbody tr").sole).to include("NVDA").and include("+1.00%")
    end

    it "gives no colour to a change that rounds to zero" do
      changes = { "UP" => 0.005, "FLAT" => 0.0, "NEARLY" => -0.004, "DOWN" => -0.005 }
      publish_movers(most_traded: changes.map { |symbol, change| market_mover(symbol, change_percent: change) })
      get "/movers"

      shown = page.css("#today-most-traded .asset-table-change span").map { |span| [span.text, span["class"]] }
      expect(shown).to eq([["+0.01%", "positive"], ["0.00%", "unchanged"], ["0.00%", "unchanged"], ["-0.01%", "negative"]])
    end

    it "leads to the companies that have a page, and only to them" do
      get "/movers"

      expect(page.css("#live_movers a").pluck("href")).to eq(["/instruments/NVDA"])
    end

    it "speaks French" do
      get "/fr/movers"

      expect(texts("#today-most-traded tbody tr").sole).to include("197 M titres")
      expect(texts("#live_movers h2")).to eq(["La dernière séance, sur tout le marché américain"])
    end

    it "changes the lists in place, so that the link in use keeps the focus" do
      poll

      expect(page.at_css("turbo-stream[target='live_movers']")["method"]).to eq("morph")
    end

    it "comes back every minute, and asks for newer ones only then", :aggregate_failures do
      poll
      expect(response.headers).to include("X-Next-Update" => "60", "X-Robots-Tag" => "noindex")
      expect(RefreshMarketMoversJob).not_to have_been_enqueued

      travel 49.seconds
      poll
      expect(RefreshMarketMoversJob).not_to have_been_enqueued

      travel 11.seconds
      poll
      expect(response.body).to include("today-gainers")
      expect(response.headers["X-Next-Update"]).to eq("1")
      expect(RefreshMarketMoversJob).to have_been_enqueued.once
    end

    it "leaves the page to our own closes once they cover the session" do
      seed_asset_values(Asset.find_by_symbol("NVDA"), [Date.new(2026, 12, 23)]) { { close: 105.0 } }
      get "/movers"

      expect(page.at_css("#live_movers").text).to be_blank
    end
  end

  it "comes back at once for movers that came during its own request", :aggregate_failures do
    allow(RefreshMarketMoversJob).to receive(:perform_later) { publish_movers(gainers: [market_mover("SA")]) }
    poll

    expect(response.body).to include("awaited-mover")
    expect(response.headers["X-Next-Update"]).to eq("1")
  end

  context "with an answer that holds no movers" do
    before { publish_movers(trading: false) }

    it "asks again a minute later, and not before", :aggregate_failures do
      poll
      expect(response.headers["X-Next-Update"]).to eq("60")
      expect(RefreshMarketMoversJob).not_to have_been_enqueued

      travel 1.minute
      poll
      expect(RefreshMarketMoversJob).to have_been_enqueued.once
    end

    it "leaves the page to our own closes" do
      get "/movers"

      expect(page.at_css("#live_movers").text).to be_blank
    end
  end

  describe "a session our own closes cover" do
    def asked_at?(time)
      travel_to time
      clear_enqueued_jobs
      poll
      expect(response.headers["X-Next-Update"]).to eq(enqueued_jobs.any? ? "1" : "300")
      enqueued_jobs.any?
    end

    before { seed_asset_values(Asset.find_by_symbol("NVDA"), [Date.new(2026, 12, 23)]) { { close: 105.0 } } }

    it "asks for nothing from the evening to the next opening", :aggregate_failures do
      expect(asked_at?(Time.utc(2026, 12, 24, 4))).to be(false)
      expect(asked_at?(Time.utc(2026, 12, 24, 14, 29))).to be(false)
      expect(asked_at?(Time.utc(2026, 12, 24, 14, 30))).to be(true)
    end

    it "asks for nothing on a holiday", :aggregate_failures do
      seed_asset_values(Asset.find_by_symbol("NVDA"), [Date.new(2026, 12, 24)]) { { close: 106.0 } }

      expect(asked_at?(Time.utc(2026, 12, 25, 15))).to be(false)
      expect(asked_at?(Time.utc(2026, 12, 28, 14, 30))).to be(true)
    end

    it "asks on a weekend only for a Friday that isn't stored", :aggregate_failures do
      expect(asked_at?(Time.utc(2027, 1, 9, 15))).to be(true)

      seed_asset_values(Asset.find_by_symbol("NVDA"), [Date.new(2027, 1, 8)]) { { close: 106.0 } }
      expect(asked_at?(Time.utc(2027, 1, 9, 15, 1))).to be(false)
    end
  end

  it "says which list is still empty" do
    publish_movers(gainers: [market_mover("SA")])
    get "/movers"

    expect(texts("#today-losers p")).to eq(["No company is down by more than 2.5% so far."])
  end

  it "waits longer once the market has closed", :aggregate_failures do
    publish_movers(gainers: [market_mover("SA")], trading: false)
    get "/movers"
    expect(texts("#live_movers p").first).to start_with("Market closed").and end_with("Pause updates")

    poll
    expect(response.headers["X-Next-Update"]).to eq("300")
  end

  it "calls late prices delayed" do
    publish_movers(gainers: [market_mover("SA", at: 16.minutes.ago)])
    get "/movers"

    expect(texts("#live_movers p").first).to eq("Delayed · Dec 23, 2026, 3:08 PM in New York Pause updates Keep screen on")
  end

  describe "the room kept for them" do
    def expected?
      get "/movers"
      texts("#live_movers section h3") == ["Biggest gains", "Biggest losses", "Most traded"] &&
        page.css("#live_movers [aria-hidden='true'] .awaited-mover").size == 30
    end

    it "is there once the session has opened", :aggregate_failures do
      expect(expected?).to be(true)

      travel_to Time.utc(2026, 12, 23, 14, 29)
      expect(expected?).to be(false)
    end

    it "is gone during a pause and with the feature switched off", :aggregate_failures do
      LiveQuotes::Board.pause(1.minute)
      expect(expected?).to be(false)

      travel 2.minutes
      Flipper.disable(:live_quotes)
      expect(expected?).to be(false)
      expect(page.at_css("[data-controller~='live-quotes']")).to be_nil
    end
  end
end
