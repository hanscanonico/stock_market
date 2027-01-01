# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The charts of the answers through MCP" do
  let(:user) { create(:user) }
  let(:token) { token_of(user) }
  let(:backtest) do
    create(:arena_backtest, :own_rules, user: user, name: "RSI under 30", benchmark_symbol: "SPY", even_split_size: 4,
                                        equity: [["2024-01-01", 100_000.0], ["2024-07-01", 210_000.4], ["2025-07-31", 300_000.6]],
                                        benchmark: [["2024-01-01", 100_000.0], ["2024-07-01", 110_000.0], ["2025-07-31", 132_000.0]],
                                        even_split: [["2024-01-01", 100_000.0], ["2025-07-31", 120_000.0]])
  end

  def drawn(name, **) = call_tool(name, token: token, **).dig("_meta", Assistant::Chart::KEY)

  def tools_with_a_page
    mcp_request("tools/list", token: token).dig("result", "tools").to_h { |tool| [tool["name"], tool["_meta"]] }.compact
  end

  it "names the page that draws them, for the assistants that can show one", :aggregate_failures do
    said = mcp_request("initialize", { protocolVersion: "2025-11-25", capabilities: {}, clientInfo: { name: "Spec", version: "1" } }, token: token)
    listed = mcp_request("resources/list", token: token).dig("result", "resources").sole
    page = mcp_request("resources/read", { uri: listed["uri"] }, token: token).dig("result", "contents").sole

    expect(said.dig("result", "capabilities"))
      .to eq("tools" => {}, "prompts" => {}, "resources" => {}, "logging" => {},
             "extensions" => { "io.modelcontextprotocol/ui" => { "mimeTypes" => ["text/html;profile=mcp-app"] } })
    expect(tools_with_a_page).to eq(%w[get_arena_agent get_backtest compare_backtests]
      .index_with({ "ui" => { "resourceUri" => listed["uri"] }, "ui/resourceUri" => listed["uri"] }))
    expect(page).to include("mimeType" => "text/html;profile=mcp-app", "text" => start_with("<!doctype html>").and(include(Assistant::Chart::KEY)))
  end

  it "draws a backtest as its page does, beside what the model reads", :aggregate_failures do
    chart = drawn("get_backtest", id: backtest.token)

    expect(chart).to include("title" => "RSI under 30", "about" => "Stocks. Buys when its 14-day RSI is below 30. Sells when its 14-day RSI is above 90", "note" => "A hypothetical backtest on real past prices.",
                             "days" => %w[2024-01-01 2024-07-01 2025-07-31], "stake" => 100_000, "log" => true, "locale" => "en",
                             "link" => { "label" => "Open on VantageLedger", "url" => "http://www.example.com/alpha-arena/backtests/#{backtest.token}" })
    expect(chart["format"]).to include("style" => "currency", "currency" => "USD", "maximumFractionDigits" => 0)
    expect(chart["lines"])
      .to eq([{ "name" => "Custom rules", "values" => [100_000, 210_000, 300_001], "color" => "rgb(14, 92, 58)", "dark" => "#3DA679", "width" => 2 },
              { "name" => "SPY buy and hold (no fees)", "values" => [100_000, 110_000, 132_000], "color" => "rgb(90, 87, 82)", "dark" => "#AAA7A2", "width" => 1.5, "dashes" => "6 4" },
              { "name" => "Equal split of its list (4)", "values" => [100_000, nil, 120_000], "color" => "#C27A12", "dark" => "#C7821C", "width" => 1.5 }])
    expect(call_tool("get_backtest", token: token, id: backtest.token)["content"].sole["text"]).not_to include("210000")
  end

  it "leaves out a line the page draws only once asked", :aggregate_failures do
    calmer = create(:arena_backtest, :calmer, user: user)

    expect(Arena::BacktestPage.for_example(calmer).chart_data[:datasets].pluck(:label)).to include("40% in SPY, the rest in cash")
    expect(drawn("get_backtest", id: calmer.token)["lines"].pluck("name")).to eq(["Momentum Rider", "SPY buy and hold (no fees)"])
  end

  it "calls a backtest without a name by its strategy" do
    backtest.update!(name: nil)

    expect(drawn("get_backtest", id: backtest.token)["title"]).to eq("Custom rules")
  end

  it "draws nothing for a backtest without a result", :aggregate_failures do
    backtest.update!(status: "running")

    expect(call_tool("get_backtest", token: token, id: backtest.token)).not_to have_key("_meta")
    expect(call_tool("get_backtest", token: token, id: "unknown")).not_to have_key("_meta")
  end

  it "draws nothing for a single day" do
    backtest.update!(equity: [["2024-01-01", 99_950.0]], benchmark: [], even_split: [])

    expect(call_tool("get_backtest", token: token, id: backtest.token)).not_to have_key("_meta")
  end

  it "gives an answer that can't be drawn without its chart", :aggregate_failures do
    allow(Arena::LineChart).to receive(:thinned).and_raise(ArgumentError)
    allow(Assistant::Server).to receive(:report)
    answer = call_tool("get_backtest", token: token, id: backtest.token)

    expect(answer).to include("isError" => false, "content" => [include("text" => include("RSI under 30"))])
    expect(answer).not_to have_key("_meta")
    expect(Assistant::Server).to have_received(:report).with(an_instance_of(ArgumentError)).once
  end

  it "sends as many days of a long backtest as a conversation has room for", :aggregate_failures do
    days = (Date.new(2021, 1, 1)..Date.new(2024, 12, 31)).map(&:iso8601)
    backtest.update!(equity: days.each_with_index.map { |day, at| [day, 100_000.0 + at] }, benchmark: [], even_split: [])
    chart = drawn("get_backtest", id: backtest.token)

    expect(chart["days"].size).to be_between(300, 400)
    expect(chart["days"].values_at(0, -1)).to eq(%w[2021-01-01 2024-12-31])
    expect(chart["lines"].sole["values"].values_at(0, 1, -1)).to eq([100_000, 100_004, 101_460])
  end

  context "with a second backtest" do
    let(:other) { create(:arena_backtest, :succeeded, user: user, equity: [["2024-07-01", 100_000.0], ["2025-07-31", 90_000.0]]) }

    def compared = drawn("compare_backtests", ids: [backtest.token, other.token])

    it "draws both over the days they share, and says what the one without a name does", :aggregate_failures do
      chart = compared

      expect(chart).to include("title" => "Backtests over the days they share", "days" => %w[2024-07-01 2025-07-31], "log" => true)
      expect(chart["lines"].map { |line| line.values_at("name", "values") })
        .to eq([["RSI under 30", [100_000, 142_857]], [other.strategy_label, [100_000, 90_000]], ["SPY buy and hold (no fees)", [100_000, 120_000]]])
      expect(chart["lines"].pluck("color", "dark").flatten.uniq.size).to eq(6)
      expect(chart.dig("link", "url")).to eq("http://www.example.com/alpha-arena/backtests")
    end

    it "tells two apart that would say the same of themselves" do
      backtest.update!(name: nil)
      twin = create(:arena_backtest, :own_rules, user: user, equity: backtest.equity, benchmark: backtest.benchmark)
      chart = drawn("compare_backtests", ids: [backtest.token, other.token, twin.token])

      expect(chart["lines"].pluck("name").first(3)).to eq(["Stocks. Buys when its 14-day RSI is below 30 (1)", other.strategy_label, "Stocks. Buys when its 14-day RSI is below 30 (3)"])
    end

    it "leads to the site's own comparison once both have a name" do
      other.update!(name: "Momentum")

      expect(compared.dig("link", "url"))
        .to eq("http://www.example.com/alpha-arena/backtests/compare?#{{ tests: [backtest.token, other.token] }.to_query}")
    end
  end

  context "with a board under way" do
    include_context "with a board under way"

    it "draws an agent beside the S&P 500, once it has two days", :aggregate_failures do
      create(:arena_snapshot, round: steady, date: monday, total_value: 100_000)
      answer = call_tool("get_arena_agent", token: token, id: "steady")
      chart = answer.dig("_meta", Assistant::Chart::KEY)

      expect(chart).to include("title" => "Steady (1 week)", "about" => "What $100,000 became", "log" => false, "days" => %w[2026-12-21 2026-12-22],
                               "note" => "Each round's result rolls into the next. This agent trades fake money at real prices.",
                               "link" => { "label" => "Open on VantageLedger", "url" => "http://www.example.com/alpha-arena/steady" })
      expect(chart["lines"].map { |line| line.values_at("name", "values") }).to eq([["Steady", [100_000, 104_000]], ["S&P 500 (SPY)", [100_000, 102_000]]])
      expect(JSON.parse(answer["content"].sole["text"])).not_to have_key("over_all_rounds")
      expect(call_tool("get_arena_agent", token: token, id: "bold")).not_to have_key("_meta")
    end

    it "gives the model what the curve of several rounds comes to", :aggregate_failures do
      last_week = create(:arena_round, :on_record, agent: steady.agent, day: monday - 7, return_pct: 10, final_value: 110_000)
      create(:arena_snapshot, round: last_week, date: monday - 3, total_value: 110_000)
      seed_asset_values(spy, [monday - 3]) { { close: 400 } }
      answer = call_tool("get_arena_agent", token: token, id: "steady")

      expect(answer.dig("_meta", Assistant::Chart::KEY, "lines").map { |line| line["values"].values_at(0, -1) }).to eq([[110_000, 114_400], [100_000, 127_500]])
      expect(JSON.parse(answer["content"].sole["text"])).to include(
        "return_percent" => 4.0,
        "over_all_rounds" => { "from" => "2026-12-18", "to" => "2026-12-22", "return_percent" => 14.4, "largest_fall_percent" => 0.0, "ended_with_usd" => 114_400.0,
                               "sp500_return_percent" => 27.5, "note" => "Each round's result rolls into the next." }
      )
    end

    it "says that the Arena was down for some of those days" do
      create(:arena_snapshot, round: steady, date: monday, total_value: 100_000)
      allow(Arena::Outage).to receive(:since).and_return(Arena::Outage.new(from: Date.new(2026, 10, 26), to: Date.new(2026, 12, 23)))

      expect(drawn("get_arena_agent", id: "steady")["note"]).to include("The Arena was down from Oct 26, 2026 to Dec 23, 2026")
    end
  end

  it "writes them in the language of the account" do
    user.update!(locale: "fr")

    expect(drawn("get_backtest", id: backtest.token)).to include("locale" => "fr", "link" => include("label" => "Ouvrir sur VantageLedger"),
                                                                 "note" => I18n.t("arena.backtests.show.shared_note", locale: :fr))
  end
end
