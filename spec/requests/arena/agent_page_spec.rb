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
      value_round(create(:arena_round, agent: agent, horizon: "month", started_on: Date.new(2026, 12, 1),
                                       starting_cash: 100_000, cash_balance: 102_360))
    end

    it "says in search how the round stands against the S&P 500" do
      get "/alpha-arena/#{agent.slug}"

      expect(html.at("title").text).to eq("Momentum Rider (1 month): Results vs the S&P 500 | VantageLedger")
      expect(description).to eq(
        "Buys the strongest recent performers, betting that trends continue. This round: +2.36% since Dec 1, 2026, " \
        "against -1.00% for the S&P 500. Fake money, with every trade shown."
      )
    end

    it "says it in French" do
      get "/fr/alpha-arena/#{agent.slug}"

      expect(description).to include("Manche en cours\u00a0: +2,36\u00A0% depuis le 1er décembre 2026, contre -1,00\u00A0% pour le S&P 500.")
    end
  end

  it "names the version of the model that played each finished round" do
    claude = create(:arena_agent, strategy_key: "claude_opus", horizon: "week")
    { Date.new(2026, 12, 14) => "claude-opus-5-5", Date.new(2026, 12, 21) => "claude-opus-5-6" }.each do |monday, model|
      create(:arena_round, agent: claude, horizon: "week", status: "settled", started_on: monday, ends_on: monday + 6,
                           return_pct: 1, benchmark_return_pct: 0)
      create(:arena_decision, agent: claude, as_of: monday, model: model)
    end
    get "/alpha-arena/#{claude.slug}"

    expect(html.css("#track-record tbody td:first-child").map { |cell| cell.text.squish.tr("\u00a0", " ") })
      .to eq(["Dec 21, 2026 Claude Opus 5.6", "Dec 14, 2026 Claude Opus 5.5"])
  end

  it "stands where the leaderboard puts it, while the next day's closes arrive", :aggregate_failures do
    day = Date.new(2026, 12, 21)
    held = create(:stock, symbol: "HELD", currency: "USD")
    spy = create(:etf, symbol: "SPY")
    create(:stock_value, asset: held, date: day, base_price: 110)
    { day - 20 => 500, day => 510, day + 1 => 600 }.each { |date, close| create(:stock_value, asset: spy, date: date, base_price: close) }
    round = create(:arena_round, agent: agent, horizon: "month", started_on: day - 20, starting_cash: 100_000, cash_balance: 0)
    create(:arena_position, round: round, asset: held, shares: 1000)
    value_round(round, on: day)
    create(:stock_value, asset: held, date: day + 1, base_price: 150)

    ["/alpha-arena?horizon=month", "/alpha-arena/#{agent.slug}"].each do |path|
      get path

      expect(html.text).to include("+10.00%", "+2.00%", "+8.00 pts", "Closing prices of Dec 21, 2026")
      expect(html.text).not_to include("+50.00%")
    end
  end

  it "writes large quantities with separators, and the year of each trade", :aggregate_failures do
    held = { round: create(:arena_round, agent: agent, horizon: "month"), shares: 143_827.0591,
             asset: create(:stock_value, asset: create(:crypto, symbol: "DOGE-USD")).asset }
    create(:arena_position, **held)
    value_round(held[:round])
    create(:arena_trade, **held, executed_on: Date.new(2026, 12, 7))

    get "/alpha-arena/#{agent.slug}"

    cells = html.css("td").map { |cell| cell.text.strip }
    expect(cells).to include("Dec 7, 2026")
    expect(cells.count("143,827.0591")).to eq(2)
  end

  it "tells a visitor that a public agent is paused, without a word about its owner's plan", :aggregate_failures do
    agent.update!(user: create(:user, :pro), paused_at: Time.utc(2027, 1, 4, 14))
    get "/alpha-arena/#{agent.slug}"

    expect(html.at("main").text.squish).to include("Paused since January 4, 2027: this agent keeps what it holds, and no longer trades.")
    expect(html.at("main").text).not_to include("free plan", "Run this one instead")
  end

  it "gives the strategy alone before a first round" do
    get "/alpha-arena/#{agent.slug}"

    expect(description).to eq("Buys the strongest recent performers, betting that trends continue. " \
                              "Fake money, with every trade shown.")
  end
end
