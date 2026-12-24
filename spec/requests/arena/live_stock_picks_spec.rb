# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Claude's holdings at current prices" do
  include ActiveJob::TestHelper

  include_context "with live quotes"
  include_context "with a board under way"

  let(:claude) { create(:arena_agent, strategy_key: "claude_opus", horizon: "week", name: "Claude Opus", slug: "opus") }
  let(:round) { create(:arena_round, agent: claude, started_on: monday, ends_on: monday + 6) }

  before do
    create(:arena_position, round: round, asset: bold_stock, entry_date: monday)
    create(:arena_position, round: round, asset: steady_stock, entry_date: tuesday)
    create(:arena_snapshot, round: round, date: tuesday)
  end

  def page = get("/alpha-arena/stock-picks", headers: { "Sec-Fetch-Dest" => "document" })
  def ask(path = "/live-stock-picks") = get(path, headers: { "Accept" => "text/vnd.turbo-stream.html" })
  def rows = response.parsed_body.css("table tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  def changes = rows.to_h { |name, _held, *figures| [name[/\w+/], figures] }

  it "shows the closes until the prices come, and asks for them", :aggregate_failures do
    page

    expect(changes).to eq("BOLD" => ["+1.00%", "+2.00%"], "STDY" => ["—", "—"])
    expect(response.body).to include("Closing prices of Dec 22, 2026", "Figures are updated once a day.")
    expect(response.parsed_body.at_css("#live_picks")["data-live-quotes-url-value"]).to eq("/live-stock-picks")
    expect(enqueued_jobs.map { |job| job["arguments"].first.sort }).to eq([%w[BOLD SPY STDY]])

    ask
    expect(response.body).to be_empty
    expect(response.headers).to include("X-Next-Update" => "1", "X-Robots-Tag" => "noindex")
  end

  # From the closes at 100 on Monday and 104 on Tuesday, and from 500 and 510 for the index.
  it "carries each change on from the close of its purchase", :aggregate_failures do
    publish_board(bold: 120.0, steady: 98.8, index: 505.0)
    ask

    expect(changes).to eq("BOLD" => ["+20.00%", "+1.00%"], "STDY" => ["-5.00%", "-0.98%"])
    expect(rows.map(&:first)).to eq(["BOLD BOLD Inc.", "STDY STDY Inc."])
    expect(response.body).to include("Prices of Dec 23, 2026, 12:00 PM in New York", "Returns and values follow current prices")
    expect(response.parsed_body.css("turbo-stream").pluck("target")).to eq(["live_picks"])
  end

  it "opens at current prices in French, without them in what search engines read", :aggregate_failures do
    publish_board
    get "/fr/alpha-arena/stock-picks"

    expect(changes.fetch("BOLD").first).to match(/\A\+20[,.]00\s?%\z/)
    expect(response.parsed_body.at_css("meta[name=description]")["content"]).not_to match(/20[,.]00/)
  end

  context "with a coin, whose closes run past those of the S&P 500" do
    let(:coin) { create(:crypto, symbol: "BTC-USD", name: "Bitcoin", currency: "USD") }

    before do
      seed_asset_values(coin, [monday, tuesday, tuesday + 1]) { |_date, i| { close: [100, 110, 150][i] } }
      coin.refresh_price_cache!
      create(:arena_position, round: round, asset: coin, entry_date: monday)
    end

    it "starts from the close that its change was measured to" do
      travel_to(Time.utc(2026, 12, 24, 1))
      publish_board
      publish(live_quote("BTC-USD", price: 165.0, previous_close: 150.0, zone: "UTC"))
      ask

      expect(changes.fetch("BTC").first).to eq("+65.00%")
    end
  end

  it "leaves the table at its closes on the day of a split" do
    publish_board
    publish(live_quote("BOLD", price: 12.0, previous_close: 10.1))
    ask

    expect(changes.fetch("BOLD").first).to eq("+1.00%")
  end

  it "has nothing to follow before Claude holds anything" do
    Arena::Position.where(round: round).delete_all
    ask
    expect(response).to have_http_status(:not_found)
  end

  it "is off with the switch", :aggregate_failures do
    Flipper.disable(:live_quotes)
    page
    expect(response.body).not_to include("live-stock-picks")

    ask
    expect(response).to have_http_status(:not_found)
  end
end
