# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The file of Claude's purchases" do
  let(:monday) { Date.new(2026, 11, 2) }
  let(:opus) { create(:arena_agent, strategy_key: "claude_opus", horizon: "week") }
  let(:round) { create(:arena_round, agent: opus, horizon: "week", started_on: monday, ends_on: monday + 6) }
  let(:stock) { create(:stock, symbol: "PANW", name: "Palo Alto Networks") }

  before do
    { create(:etf, symbol: "SPY") => [100, 101], stock => [50, 55] }.each do |asset, closes|
      closes.each_with_index { |close, day| create(:stock_value, asset: asset, date: monday + day, base_price: close) }
    end
  end

  def buy(asset, in_round: round, day: 0, **attributes)
    create(:arena_position, round: in_round, asset: asset, entry_date: monday + day, **attributes)
  end

  def decide(reason, agent: opus, day: 0)
    create(:arena_decision, agent: agent, as_of: monday + day, picks: [{ asset_id: stock.id, symbol: "PANW", reason: reason }])
  end

  def lines
    get "/alpha-arena/claude/purchases.csv"
    CSV.parse(response.body, headers: true).map(&:to_h)
  end

  it "gives each purchase with the reason of that day and what came next", :aggregate_failures do
    buy(stock, status: "closed", exit_date: monday + 1)
    decide("Up 40% in 20 days, \"strong\".")
    decide("Another day.", day: 1)

    expect(lines).to eq([{
      "model" => "Claude Opus", "model_id" => "claude-opus-5-5", "round_length" => "week",
      "round_started_on" => "2026-11-02", "symbol" => "PANW", "name" => "Palo Alto Networks",
      "bought_on" => "2026-11-02", "sold_on" => "2026-11-03", "measured_from" => "2026-11-02",
      "measured_to" => "2026-11-03", "change_pct" => "10.00", "sp500_change_pct" => "1.00",
      "reason" => "Up 40% in 20 days, \"strong\"."
    }])
    expect(response.headers).to include("Content-Type" => "text/csv", "Cache-Control" => "max-age=3600, public")
    expect(response.headers["Content-Disposition"]).to include('attachment; filename="claude-purchases.csv"')
  end

  it "leaves the changes empty until there is a later close" do
    buy(stock, day: 1)

    expect(lines.sole).to include("bought_on" => "2026-11-03", "sold_on" => nil, "measured_to" => nil,
                                  "change_pct" => nil, "sp500_change_pct" => nil, "reason" => nil)
  end

  it "keeps a spreadsheet from running a reason as a formula" do
    buy(stock)
    decide("+45% breakout")

    expect(lines.sole["reason"]).to eq("'+45% breakout")
  end

  it "is the same file for everyone, as one copy is kept for all", :aggregate_failures do
    buy(create(:commodity, symbol: "NG=F", name: "Natural Gas"))
    sign_in create(:user)
    get "/watchlist"
    get "/alpha-arena/claude/purchases.csv", headers: { "Accept-Language" => "fr" }

    expect(response.body).to include("Natural Gas")
    expect(response.headers["Set-Cookie"]).to be_blank
  end

  it "holds only what the Claude agents of the Arena bought" do
    monkey = create(:arena_agent, strategy_key: "random_monkey", horizon: "week")
    unlisted = create(:arena_agent, strategy_key: "claude_haiku", horizon: "continuous", public: false)
    [monkey, unlisted].each { |agent| buy(stock, in_round: create(:arena_round, agent: agent, horizon: agent.horizon)) }

    expect(lines).to be_empty
  end

  it "is linked and described on the Claude page, in both languages", :aggregate_failures do
    buy(stock)

    { "/alpha-arena/claude" => "Purchases by Claude AI models", "/fr/alpha-arena/claude" => "Achats des modèles" }
      .each do |path, name|
        get path
        page = response.parsed_body
        dataset = page.css("script[type='application/ld+json']").map { |script| JSON.parse(script.text) }
                      .find { |data| data["@type"] == "Dataset" }

        expect(page.at("#purchases a[href='/alpha-arena/claude/purchases.csv']")).to be_present
        expect(dataset).to include("name" => a_string_starting_with(name), "temporalCoverage" => "2026-11-02/..",
                                   "license" => "https://creativecommons.org/licenses/by/4.0/")
        expect(dataset["description"].length).to be_between(50, 5000)
        expect(dataset["distribution"].sole["contentUrl"]).to end_with("/alpha-arena/claude/purchases.csv")
      end
  end
end
