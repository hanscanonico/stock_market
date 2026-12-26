# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The screener asked through MCP" do
  let(:user) { create(:user) }
  let(:token) { token_of(user) }
  let(:oversold) { { indicator: "rsi", comparator: "is_below", threshold: 30 } }

  def ask(**) = answer_to("run_screener", token: token, **)

  # 60 weekdays that end yesterday, each +step+ away from the one before.
  def moving(symbol, step, factory: :stock)
    dates = ((Date.current - 90)..Date.yesterday).select(&:on_weekday?).last(60)
    create(factory, symbol: symbol, name: "#{symbol} Inc.").tap do |asset|
      seed_asset_values(asset, dates) { |_date, index| { close: 200 + (step * index) } }
    end
  end

  before do
    moving("FALL", -1)
    moving("RISE", 1)
    moving("COIN-USD", -1, factory: :crypto)
  end

  it "names the assets that meet a condition, with the value and the day it was read on", :aggregate_failures do
    answer = ask(**oversold, category: "stock")

    expect(answer).to include("matches_found" => 1, "scans_left_today" => 4)
    expect(answer["matches"].sole).to include("symbol" => "FALL", "name" => "FALL Inc.", "category" => "stock", "value" => 0.0,
                                              "as_of" => Date.current.prev_weekday.iso8601)
  end

  it "compares an indicator with another, or with the price" do
    above = ask(indicator: "sma", period: 20, comparator: "is_above", compare_indicator: "price")
    expect(above["matches"].pluck("symbol")).to eq(%w[COIN-USD FALL])

    expect(ask(indicator: "sma", period: 20, comparator: "is_above", compare_indicator: "sma", compare_period: 50)["matches"]
      .pluck("symbol")).to eq(["RISE"])
  end

  it "puts the farthest from the threshold first, and says how many it left out", :aggregate_failures do
    stub_const("Assistant::RunScreener::MOST", 1)
    answer = ask(indicator: "sma", period: 20, comparator: "is_above", threshold: 100)

    expect(answer["matches"].pluck("symbol")).to eq(["RISE"])
    expect(answer).to include("matches_found" => 3, "note" => "Only the first 1 are listed.")
  end

  it "scans the watchlist of the user alone", :aggregate_failures do
    expect(ask(**oversold, category: "watchlist")).to eq("The watchlist is empty.")
    create(:user).watchlist_items.watch(Asset.find_by_symbol("FALL"))
    user.watchlist_items.watch(Asset.find_by_symbol("COIN-USD"))

    expect(ask(**oversold, category: "watchlist")["matches"].pluck("symbol")).to eq(["COIN-USD"])
  end

  it "says what a condition lacks, at no cost", :aggregate_failures do
    expect(ask(indicator: "macd", comparator: "is_above", threshold: 0)).to include("macd, signal, histogram")
    expect(ask(indicator: "rsi", comparator: "is_below")).to eq("The comparison needs a number or an indicator")
    expect(ScreenerUsage.count).to eq(0)
  end

  describe "the scans of a day" do
    def scan_on_the_site(threshold)
      get screeners_path, params: { indicator_kind: "rsi", period: 14, output: "value", comparator: "is_below", threshold: threshold }
      response.body
    end

    before { sign_in user }

    it "are the same on the site and here, whichever comes first", :aggregate_failures do
      3.times { |index| scan_on_the_site(40 + index) }
      2.times { |index| ask(**oversold, threshold: 30 + index) }

      refused = call_tool("run_screener", token: token, **oversold, threshold: 20)
      expect(refused["isError"]).to be(true)
      expect(refused["content"].sole["text"])
        .to eq("You have used the 5 screener scans a day of the free plan, which the site and your assistants share. " \
               "They start again at 00:00 UTC. Pro has no daily limit: http://www.example.com/pricing")
      expect(scan_on_the_site(50)).to include(CGI.escapeHTML(I18n.t("gates.screener_limit", limit: 5)))
    end

    it "count the same scan once, asked here and there", :aggregate_failures do
      scan_on_the_site(30)
      expect(ask(**oversold)["scans_left_today"]).to eq(4)
      expect(ScreenerUsage.used_today(user)).to eq(1)
    end

    it "have no limit on Pro" do
      user.update!(plan: "pro")

      answers = Array.new(6) { |index| ask(**oversold, threshold: 20 + index) }
      expect(answers.last).to include("matches_found" => 2)
      expect(answers.last.keys).not_to include("scans_left_today")
    end
  end
end
