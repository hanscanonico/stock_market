# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena agent page" do
  let(:html) { response.parsed_body }
  let(:agent) { create(:arena_agent, name: "Momentum Rider", strategy_key: "momentum_5d", horizon: "month") }

  def description = html.at("meta[name=description]")["content"]

  context "with a round under way" do
    before do
      spy = create(:etf, symbol: "SPY")
      { 1 => 100, 10 => 101, 18 => 99 }.each do |day, close|
        create(:stock_value, asset: spy, date: Date.new(2026, 12, day), base_price: close)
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

    it "opens on what its money became since the first day, then on what each round starts with", :aggregate_failures do
      value_round(agent.current_round, on: Date.new(2026, 12, 1))
      get "/alpha-arena/#{agent.slug}"

      titles = html.css("main h2").map { |title| title.text.squish }
      expect(titles.first(3)).to eq(["Since Dec 1, 2026, Momentum Rider has done better than the S&P 500",
                                     "The round that began Dec 1, 2026", "What it holds now"])
      expect(html.at("main").text.squish).to include("a fake $100,000 had become $102,360. In the S&P 500 it would have become $99,000.",
                                                     "Each round begins with $100,000.")
      expect(html.at("main").text).not_to include("The chart above carries")
    end

    it "says that the chart chains the rounds, once one is over" do
      over = create(:arena_round, :on_record, agent: agent, day: Date.new(2026, 11, 30))
      create(:arena_snapshot, round: over, date: over.ends_on, total_value: 104_000)
      value_round(agent.current_round, on: Date.new(2026, 12, 1))
      get "/alpha-arena/#{agent.slug}"

      expect(html.at("main").text.squish)
        .to include("Each round begins with $100,000. The chart above carries the result of one into the next.")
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

  describe "the other lengths of round" do
    let(:tabs) { html.at("nav[aria-label='Round length']") }

    it "leads to the agents that play the same strategy over them, shortest first", :aggregate_failures do
      agent
      week, _year = %w[week year].map { |horizon| create(:arena_agent, strategy_key: "momentum_5d", horizon: horizon) }
      create(:arena_agent, strategy_key: "momentum_5d", horizon: "two_months", user: create(:user, :pro))
      create(:arena_agent, strategy_key: "oversold_rsi", horizon: "two_weeks")
      get "/alpha-arena/#{agent.slug}"

      expect(tabs.css("a").map(&:text)).to eq(["1 week", "1 month", "1 year"])
      expect(tabs.at("a[aria-current=page]").text).to eq("1 month")
      expect(tabs.at("a")["href"]).to eq("/alpha-arena/#{week.slug}")
    end

    it "gives way to the length alone on a member's agent", :aggregate_failures do
      create(:arena_agent, strategy_key: "momentum_5d", horizon: "week")
      agent.update!(user: create(:user, :pro))
      get "/alpha-arena/#{agent.slug}"

      expect(tabs).to be_nil
      expect(html.at("main .badge").text).to eq("1 month")
    end
  end

  it "ends on an agent for one's own AI after Claude's, and on one's own rules after the others", :aggregate_failures do
    assistant = create(:arena_agent, strategy_key: "assistant_picks", user: create(:user, :pro))
    last_titles = [create(:arena_agent, strategy_key: "claude_opus"), assistant, agent].map do |shown|
      get "/alpha-arena/#{shown.slug}"
      response.parsed_body.css("main h2").last.text
    end

    expect(last_titles).to eq(["Would your own AI do better?", "Would your own AI do better?", "Think your strategy beats the S&P 500?"])
  end

  it "keeps showing what the money became after the last round of a paused agent", :aggregate_failures do
    agent.update!(user: create(:user, :pro), paused_at: Time.utc(2027, 1, 4, 14))
    round = create(:arena_round, :on_record, agent: agent, day: Date.new(2026, 12, 31))
    { round.started_on => 100_000, round.ends_on => 104_000 }.each do |date, value|
      create(:arena_snapshot, round: round, date: date, total_value: value)
    end
    get "/alpha-arena/#{agent.slug}"

    expect(html.at("main").text.squish).to include("What $100,000 became", "a fake $100,000 had become $104,000.", "This agent has no round under way.")
    expect(html.css("main h2").map(&:text)).not_to include("The round that began")
  end

  it "gives the strategy alone before a first round" do
    get "/alpha-arena/#{agent.slug}"

    expect(description).to eq("Buys the strongest recent performers, betting that trends continue. " \
                              "Fake money, with every trade shown.")
  end
end
