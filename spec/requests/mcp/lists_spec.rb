# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The watchlist and the price alerts through MCP" do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:token) { token_of(user) }
  let(:stranger) { create(:user) }
  let!(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  before do
    travel_to Time.utc(2026, 12, 23, 17)
    seed_asset_values(apple, [Date.new(2026, 12, 21), Date.new(2026, 12, 22)]) { |_date, index| { close: 340 + index } }
  end

  describe "the watchlist" do
    it "takes an asset, which the site then shows, and gives it back", :aggregate_failures do
      expect(ask("add_to_watchlist", symbol: "AAPL")).to include("watchlist" => "added", "asset" => a_hash_including("symbol" => "AAPL"))
      expect(ask("add_to_watchlist", symbol: "AAPL")).to include("watchlist" => "already there")

      sign_in user
      get watchlist_path
      expect(response.body).to include("Apple Inc.")
      expect(ask("get_watchlist")).to match("total" => 1, "assets" => [a_hash_including("symbol" => "AAPL", "price" => 341.0, "as_of" => "2026-12-22")])

      expect(ask("remove_from_watchlist", symbol: "AAPL")).to include("watchlist" => "removed")
      expect(ask("remove_from_watchlist", symbol: "AAPL")).to include("watchlist" => "was not there")
      expect(ask("get_watchlist")).to eq("total" => 0, "assets" => [])
    end

    it "is that of the token's owner alone", :aggregate_failures do
      stranger.watchlist_items.watch(apple)

      expect(ask("get_watchlist")["total"]).to eq(0)
      ask("remove_from_watchlist", symbol: "AAPL")
      expect(stranger.watchlist_items.count).to eq(1)
    end

    it "counts as a first step for a newcomer" do
      expect { ask("add_to_watchlist", symbol: "AAPL") }.to change { user.reload.activated_at }.from(nil)
    end

    it "answers for a symbol we don't have" do
      expect(ask("add_to_watchlist", symbol: "NOPE")).to include('no asset with the symbol "NOPE"')
    end
  end

  describe "the price alerts" do
    it "sets one that the site then shows", :aggregate_failures do
      created = ask("create_price_alert", symbol: "AAPL", price: 323.95)
      expect(created).to include("alert" => "created", "symbol" => "AAPL", "currency" => "USD", "goes_off_if" => "falls to 323.95",
                                 "price_now" => 341.0, "as_of" => "2026-12-22")
      expect(user.reload).to have_attributes(activated_at: be_present)

      sign_in user
      get indicator_alerts_path
      expect(response.body).to include("Apple Inc.", "$323.95")
    end

    it "lists them, with what became of each", :aggregate_failures do
      create(:price_alert, user: stranger, asset: apple)
      create(:price_alert, user: user, asset: apple, price: 350)
      create(:price_alert, user: user, asset: apple, active: false, reached_on: Date.new(2026, 12, 22), reached_price: 341)
      list = ask("list_price_alerts")

      expect(list["alerts"].first).to include("symbol" => "AAPL", "goes_off_if" => "rises to 350.0", "status" => "active", "set_on" => "2026-12-23")
      expect(list["alerts"].second).to include("status" => "reached", "reached_on" => "2026-12-22", "reached_price" => 341.0)
      expect(list).to include("total" => 2, "active_alerts" => { "used" => 1, "limit" => 1, "counts" => "price and indicator alerts" })
    end

    it "says which ones the free plan paused, and why" do
      create(:price_alert, user: user, asset: apple)
      create(:price_alert, user: user, asset: apple, active: false)
      create(:price_alert, user: user, asset: apple, active: false, paused_by_plan: true)

      expect(ask("list_price_alerts")["alerts"].pluck("status", "paused_because"))
        .to eq([["active", nil], ["paused", "the free plan keeps 1 on"], ["paused", nil]])
    end

    it "refuses a second active one on the free plan, and creates nothing", :aggregate_failures do
      create(:indicator_alert, user: user, asset: apple)
      expect(refusal_of("create_price_alert", symbol: "AAPL", price: 300))
        .to eq("No alert was created: the free plan has 1 active alert, on a price or an indicator, and there is no room left. " \
               "Pause or delete one at http://www.example.com/indicator_alerts. Pro has no limit: http://www.example.com/pricing")
      expect(PriceAlert.count).to eq(0)
    end

    it "leads a French user to the pages in French, and to those with one address" do
      user.update!(locale: "fr")
      create(:indicator_alert, user: user, asset: apple)
      refused = call_tool("create_price_alert", token: token, symbol: "AAPL", price: 300)

      expect(refused["content"].sole["text"])
        .to include("http://www.example.com/indicator_alerts", "http://www.example.com/fr/pricing")
    end

    it "sets as many as they like for a Pro user" do
      user.update!(plan: "pro")
      3.times { |index| ask("create_price_alert", symbol: "AAPL", price: 300 + index) }

      expect(user.price_alerts.active.count).to eq(3)
    end

    it "says why a price can't be waited for", :aggregate_failures do
      expect(refusal_of("create_price_alert", symbol: "AAPL", price: 341)).to start_with("No alert was created: ")

      expect(call_tool("create_price_alert", token: token, symbol: "AAPL", price: -5)["isError"]).to be(true)
      expect(PriceAlert.count).to eq(0)
    end
  end
end
