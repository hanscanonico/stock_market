# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Claude's picks on an instrument page" do
  include ActiveSupport::Testing::TimeHelpers

  let(:today) { Date.new(2026, 11, 10) }
  let(:panw) { create(:stock, symbol: "PANW", name: "Palo Alto Networks", current_price_date: today) }
  let(:other) { create(:stock, symbol: "NET") }
  let(:opus) { claude("claude_opus", "Claude Opus") }

  before do
    travel_to today + 12.hours
    prices(create(:etf, symbol: "SPY"), 100, 101)
    prices(panw, 50, 55)
  end

  def prices(asset, yesterday, today_close)
    create(:stock_value, asset: asset, date: today - 1, base_price: yesterday)
    create(:stock_value, asset: asset, date: today, base_price: today_close)
  end

  def claude(strategy, name, **attributes)
    create(:arena_agent, strategy_key: strategy, name: name, horizon: "week", **attributes)
  end

  def decide(agent, on:, picks:)
    create(:arena_decision, agent: agent, as_of: on, picks: picks.map do |asset, reason|
      { asset_id: asset.id, symbol: asset.symbol, reason: reason }
    end)
  end

  def round_of(agent, **attributes)
    create(:arena_round, agent: agent, started_on: today - 1, ends_on: today + 5, **attributes)
  end

  def buy(round, asset, **attributes)
    create(:arena_position, round: round, asset: asset, entry_date: today - 1, status: "open", **attributes)
    create(:arena_snapshot, round: round, date: today)
  end

  def section(path = "/instruments/PANW")
    get path
    response.parsed_body.at(".asset-claude-picks")
  end

  def summary(...) = section(...).at("p").text

  def quotes = section.css("li").map { |quote| quote.text.squish }

  it "says what Claude wrote last, who holds it and how the purchases did", :aggregate_failures do
    claude("claude_haiku", "Claude Haiku")
    buy(round_of(opus), panw)
    decide(opus, on: today, picks: [[other, "Strong trend."], [panw, "Up 40% in 20 days."]])

    expect(section.at("h2").text).to eq("What Claude last wrote about Palo Alto Networks")
    expect(summary).to end_with(
      "On Nov 10, 2026, 1 of their 2 agents held it. They have bought it once, on Nov 9, 2026. Where there is a later " \
      "close, its price then changed by +10.00% on average, against +1.00% for the S&P 500 over the same days."
    )
    expect(quotes).to eq(["Claude Opus Nov 10, 2026, number 2 of 2 on its list Up 40% in 20 days."])
    expect(section.at("li a")["href"]).to eq("/alpha-arena/#{opus.slug}")
  end

  it "speaks French around Claude's English", :aggregate_failures do
    claude("claude_haiku", "Claude Haiku")
    buy(round_of(opus), other)
    decide(opus, on: today, picks: [[panw, "Up 40% in 20 days."]])

    expect(summary("/fr/instruments/PANW")).to end_with(
      "Le 10 novembre 2026, aucun de leurs 2 agents n'en détenait. Aucun n'en a acheté pour l'instant."
    )
    expect(section("/fr/instruments/PANW").at("li p[lang=en]").text).to eq("Up 40% in 20 days.")
  end

  it "keeps the newest pick of each model, and the best ranked of one day" do
    month = claude("claude_opus", "Claude Opus", horizon: "month")
    haiku = claude("claude_haiku", "Claude Haiku")
    decide(opus, on: today - 1, picks: [[panw, "Yesterday."]])
    decide(opus, on: today, picks: [[other, "First."], [panw, "Second."]])
    decide(month, on: today, picks: [[panw, "Best."]])
    decide(haiku, on: today - 3, picks: [[panw, "Haiku."]])

    expect(quotes.map { |quote| quote.split.last }).to eq(%w[Best. Haiku.])
  end

  it "says so if the model has left the instrument out since" do
    decide(opus, on: today - 2, picks: [[panw, "Room to run."]])
    decide(opus, on: today, picks: [[other, "Better."]])

    expect(quotes).to eq(["Claude Opus Nov 8, 2026, number 1 of 1 on its list Not on its list since Room to run."])
  end

  it "counts as held only what an open round still holds" do
    buy(round_of(opus), panw, status: "closed", exit_date: today)
    buy(round_of(opus, status: "settled"), panw)
    decide(opus, on: today, picks: [[panw, "Up."]])

    expect(summary).to include("none of their 1 agents held it. They have bought it 2 times")
  end

  it "says which currency a foreign price is in" do
    panw.update!(currency: "EUR")
    buy(round_of(opus), panw)
    decide(opus, on: today, picks: [[panw, "Up."]])

    expect(summary).to end_with("Its price is in EUR, and the S&P 500 in dollars.")
  end

  it "prints the model's text as text" do
    decide(opus, on: today, picks: [[panw, "<script>alert(1)</script> RSI < 30"]])

    expect(section.at("li p[lang=en]").inner_html).to eq("&lt;script&gt;alert(1)&lt;/script&gt; RSI &lt; 30")
  end

  it "stays for two weeks after the last pick, then goes", :aggregate_failures do
    decision = decide(opus, on: today - 14, picks: [[panw, "Old."]])
    expect(section).to be_present

    decision.update!(as_of: today - 15)
    expect(section).to be_nil
  end

  it "is left out for a company that was bought out" do
    paid = AssetTakeover.new(symbol: "PANW", closed_on: today - 1, cash_per_share: 60)
    stub_const("AssetTakeover::REGISTRY", { "PANW" => paid })
    decide(opus, on: today, picks: [[panw, "Very low volatility."]])

    expect(section).to be_nil
  end

  it "says nothing about holdings between two rounds" do
    buy(round_of(opus, status: "settled"), panw)
    decide(opus, on: today, picks: [[panw, "Up."]])

    expect(summary).to include("buys only from the first five. They have bought it once")
  end

  it "is left out for an instrument that only another one's pick names" do
    decide(opus, on: today, picks: [[other, "Better than PANW."]])

    expect(section).to be_nil
  end

  it "never quotes a retired agent or one that is not listed" do
    decide(claude("claude_opus", "Old Opus", active: false), on: today, picks: [[panw, "Retired."]])
    unlisted = claude("claude_haiku", "Private Haiku", public: false, horizon: "continuous")
    decide(unlisted, on: today, picks: [[panw, "Private."]])

    expect(section).to be_nil
  end

  it "does not count what an agent that is not listed holds or buys" do
    unlisted = claude("claude_haiku", "Private Haiku", public: false, horizon: "continuous")
    buy(round_of(unlisted, horizon: "continuous", ends_on: nil), panw)
    buy(round_of(opus), other)
    decide(opus, on: today, picks: [[panw, "Up."]])

    expect(summary).to include("none of their 1 agents held it. None has bought it so far.")
  end
end
