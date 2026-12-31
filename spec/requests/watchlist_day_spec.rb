# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The day of a watchlist in a sentence" do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:user) { create(:user) }

  before do
    travel_to Time.utc(2026, 12, 23, 18)
    login_as(user, scope: :user)
  end

  def follow(symbol, change, factory: :stock, date: Date.new(2026, 12, 22), **)
    asset = create(factory, symbol: symbol, currency: "USD", current_price: 100, daily_change_percent: change, current_price_date: date, **)
    create(:watchlist_item, user: user, asset: asset)
  end

  def sentence
    get "/watchlist"
    response.parsed_body.at_css("#watchlist_day")&.text&.squish
  end

  def answer
    get followed_address, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    template = response.parsed_body.at_css("turbo-stream[target=watchlist_day] template")
    template.inner_html.gsub(/<[^>]+>/, "").squish if template
  end

  it "counts what went up and down, and names the largest move" do
    follow("AAPL", 1.5)
    follow("MSFT", -4.1)
    follow("NVDA", 0)
    follow("TSLA", 2)

    expect(sentence).to eq("2 up, 1 down, 1 unchanged. Largest move: MSFT -4.10%")
  end

  it "is written in French" do
    user.update!(locale: "fr")
    { "AAPL" => 1.5, "MSFT" => -4.1, "TSLA" => 2 }.each { |symbol, change| follow(symbol, change) }

    expect(sentence.tr("\u00A0\u202F", "  ")).to eq("2 en hausse, 1 en baisse. Plus forte variation : MSFT -4,10 %")
  end

  it "counts a rate without comparing its points with percentages" do
    follow("AAPL", 0.1)
    follow("MSFT", 0.2)
    rate = follow("^TNX", nil, factory: :interest_rate).asset
    seed_asset_values(rate, [Date.new(2026, 12, 21), Date.new(2026, 12, 22)]) { |_date, i| { close: [9, 4][i] } }

    expect(sentence).to eq("2 up, 1 down. Largest move: MSFT +0.20%")
  end

  it "names no largest move among prices that didn't change" do
    %w[AAPL MSFT TSLA].each { |symbol| follow(symbol, 0) }

    expect(sentence).to eq("3 unchanged.")
  end

  it "leaves out the change of a price older than the last one still current" do
    { "AAPL" => 1, "MSFT" => 2 }.each { |symbol, change| follow(symbol, change) }
    follow("TSLA", 3, date: Asset.stale_cutoff)
    follow("NVDA", 40, date: Asset.stale_cutoff - 1)

    expect(sentence).to eq("Each in its latest session: 3 up. Largest move: TSLA +3.00%")
  end

  context "with stocks and a coin on a Saturday" do
    before do
      travel_to Time.utc(2026, 12, 26, 12)
      follow("AAPL", 1.5, date: Date.new(2026, 12, 24))
      follow("MSFT", -0.5, date: Date.new(2026, 12, 24))
      follow("BTC-USD", 3, factory: :crypto, name: "Bitcoin", date: Date.new(2026, 12, 25))
    end

    it "says that their sessions differ" do
      expect(sentence).to eq("Each in its latest session: 2 up, 1 down. Largest move: Bitcoin +3.00%")
    end

    it "says so in French" do
      user.update!(locale: "fr")
      expect(sentence.tr("\u00A0\u202F", "  "))
        .to eq("Chacun à sa dernière séance : 2 en hausse, 1 en baisse. Plus forte variation : Bitcoin +3,00 %")
    end
  end

  it "isn't asked for with the ideas of an empty watchlist", :aggregate_failures do
    create(:stock, symbol: "AAPL", current_price: 100)
    get "/watchlist"

    expect(followed_address).to include("AAPL")
    expect(followed_address).not_to include("summed")
  end

  it "waits for three assets", :aggregate_failures do
    expect(sentence).to be_nil
    follow("AAPL", 1)
    follow("MSFT", 2)
    expect(sentence).to be_nil
  end

  it "is left out of a list too long for the answers to follow" do
    stub_const("LiveQuotes::PriceList::MOST", 3)
    %w[AAPL MSFT TSLA].each { |symbol| follow(symbol, 1) }

    expect(sentence).to be_nil
  end

  it "follows the prices of the open page", :aggregate_failures do
    %w[AAPL MSFT TSLA].each { |symbol| follow(symbol, 1) }
    expect(sentence).to eq("3 up. Largest move: AAPL +1.00%")

    publish(live_quote("AAPL", price: 101.0), live_quote("MSFT", price: 93.0), live_quote("TSLA", price: 102.0))
    expect(answer).to eq("2 up, 1 down. Largest move: MSFT -7.00%")
  end

  it "stays as it is while a price is on its way" do
    %w[AAPL MSFT TSLA].each { |symbol| follow(symbol, 1) }
    get "/watchlist"
    publish(live_quote("AAPL", price: 101.0))
    allow(LiveQuotes::Board).to receive(:expected?).and_return(true)

    expect(answer).to be_nil
  end
end
