# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Then and now" do
  def robots = response.parsed_body.at_css("meta[name=robots]")&.[]("content")
  def canonical = response.parsed_body.at_css("link[rel=canonical]")["href"]

  def seed(symbol, size: 1_200, factory: :index)
    sessions = (Date.new(2018, 1, 1)..).lazy.select(&:on_weekday?).first(size)
    seed_asset_values(create(factory, symbol: symbol), sessions) { |_date, i| { open: 100 + (i % 50), close: 100 + (i % 50) } }
  end

  it "lets search engines index the page and the ready pairs", :aggregate_failures do
    get "/then-and-now"
    expect([response.status, robots, canonical]).to eq([200, nil, "https://vantage-ledger.com/then-and-now"])

    get "/fr/then-and-now/stock-market-vs-1929"
    expect([response.status, robots, canonical]).to eq([200, nil, "https://vantage-ledger.com/fr/then-and-now/stock-market-vs-1929"])
    expect(response.parsed_body.at_css("meta[property='og:image']")["content"]).to include("/share/then_and_now_top_1929-fr.png?v=")
  end

  it "keeps a visitor's own pair out of their index, at the address of its question", :aggregate_failures do
    seed("^GSPC")
    get "/then-and-now", params: { symbol: "^gspc", start: "2021-06-01", other: "2018-03-01" }

    expect(response).to have_http_status(:ok)
    expect(robots).to eq("noindex")
    expect(canonical).to eq("https://vantage-ledger.com/then-and-now?other=2018-03-01&start=2021-06-01&symbol=%5EGSPC")
    expect(response.parsed_body.at_css("#then_and_now_headline").text).to start_with("308 sessions after June 1, 2021, the S&P 500 was up 6%. At the same point after March 1, 2018, it was ")
  end

  it "says what is wrong with a question it can't answer", :aggregate_failures do
    get "/then-and-now", params: { symbol: "NOPE", start: "2021-06-01", other: "2018-03-01" }

    expect(response).to have_http_status(:ok)
    expect(robots).to eq("noindex")
    expect(response.parsed_body.at_css(".form-error").text).to eq("We have no prices for “NOPE”.")
  end

  it "never shows back a list or a set of fields given for a choice", :aggregate_failures do
    get "/then-and-now", params: { symbol: ["NOPE"], start: { a: "1" }, other: "2018-03-01" }

    expect(response.parsed_body.at_css(".form-error").text).to eq(I18n.t("then_and_now.problems.incomplete"))
    expect(response.parsed_body.at_css("main").text).not_to include("NOPE")
  end

  it "names a company by its name, not its ticker, in its sentences", :aggregate_failures do
    %w[CSCO CSGP].each { seed(it, factory: :stock) }

    get "/then-and-now", params: { symbol: "CSCO", start: "2021-06-01", other: "2018-03-01" }
    expect(response.parsed_body.at_css("#then_and_now_headline").text).to include(", Cisco was")

    get "/then-and-now", params: { symbol: "CSGP", start: "2021-06-01", other: "2018-03-01" }
    headline = response.parsed_body.at_css("#then_and_now_headline").text
    expect(headline).to include(", #{Asset.find_by(symbol: 'CSGP').processed_name} was")
    expect(headline).not_to include("CSGP")
  end

  it "has no page for a pair it doesn't know" do
    get "/then-and-now/golden-cross"

    expect(response).to have_http_status(:not_found)
  end

  context "when a ready pair has no prices yet" do
    it "says" do
      get "/then-and-now/nvidia-vs-cisco"

      expect(response.parsed_body.at_css("main").text).to include(I18n.t("movers.no_prices"))
    end
  end
end
