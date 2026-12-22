# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena agent page" do
  let(:html) { response.parsed_body }
  let(:agent) { create(:arena_agent, name: "Momentum Rider", strategy_key: "momentum_5d", horizon: "month") }

  def description = html.at("meta[name=description]")["content"]

  context "with a round under way" do
    before do
      spy = create(:etf, symbol: "SPY")
      { Date.new(2026, 12, 1) => 100, Date.new(2026, 12, 18) => 99 }.each do |date, close|
        create(:stock_value, asset: spy, date: date, base_price: close)
      end
      create(:arena_round, agent: agent, horizon: "month", started_on: Date.new(2026, 12, 1), starting_cash: 100_000,
                           cash_balance: 102_360)
    end

    it "says in search how the round stands against the S&P 500" do
      get "/alpha-arena/#{agent.slug}"

      expect(html.at("title").text).to eq("Momentum Rider (1 Month): Trades and Results vs the S&P 500 | VantageLedger")
      expect(description).to eq(
        "Buys the strongest recent performers, betting that trends continue. This round: +2.36% since Dec 1, 2026, " \
        "against -1.00% for the S&P 500. Fake money, with every trade shown."
      )
    end

    it "says it in French" do
      get "/fr/alpha-arena/#{agent.slug}"

      expect(description).to include("Manche en cours : +2.36% depuis le 1er décembre 2026, contre -1.00% pour le S&P 500.")
    end
  end

  it "gives the strategy alone before a first round" do
    get "/alpha-arena/#{agent.slug}"

    expect(description).to eq("Buys the strongest recent performers, betting that trends continue. " \
                              "Fake money, with every trade shown.")
  end
end
