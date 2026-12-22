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
    { 0 => [100, 50], 1 => [101, 55] }.each do |day, (index, price)|
      create(:stock_value, asset: spy, date: today - 1 + day, base_price: index)
      create(:stock_value, asset: panw, date: today - 1 + day, base_price: price)
    end
  end

  def spy = @spy ||= create(:etf, symbol: "SPY")

  def claude(strategy, name, **attributes)
    create(:arena_agent, strategy_key: strategy, name: name, horizon: "week", **attributes)
  end

  def decide(agent, on:, picks:)
    create(:arena_decision, agent: agent, as_of: on, picks: picks.map do |asset, reason|
      { asset_id: asset.id, symbol: asset.symbol, reason: reason }
    end)
  end

  def buy(agent, asset, status: "open")
    round = create(:arena_round, agent: agent, started_on: today - 1, ends_on: today + 5)
    create(:arena_position, round: round, asset: asset, entry_date: today - 1, status: status,
                            exit_date: (today if status == "closed"))
  end

  def section(path = "/instruments/PANW")
    get path
    response.parsed_body.at(".asset-claude-picks")
  end

  def quotes = section.css("li").map { |quote| quote.text.squish }

  it "says what Claude wrote last, who holds it and how the purchases did", :aggregate_failures do
    claude("claude_haiku", "Claude Haiku")
    buy(opus, panw)
    decide(opus, on: today, picks: [[other, "Strong trend."], [panw, "Up 40% in 20 days."]])

    expect(section.at("h2").text).to eq("What Claude says about Palo Alto Networks")
    expect(section.at("p").text).to eq(
      "In the Alpha Arena, Claude models trade fake money and give a reason for each pick. After the session of " \
      "Nov 10, 2026, 1 of their 2 agents held it. They have bought it 1 time, on Nov 9, 2026. Its average change " \
      "after a purchase was +10.00%, against +1.00% for the S&P 500 over the same days."
    )
    expect(quotes).to eq(["Claude Opus Nov 10, 2026, rank 2 of 2 Up 40% in 20 days."])
    expect(section.at("li a")["href"]).to eq("/alpha-arena/#{opus.slug}")
  end

  it "speaks French around Claude's English", :aggregate_failures do
    decide(opus, on: today, picks: [[panw, "Up 40% in 20 days."]])

    expect(section("/fr/instruments/PANW").at("p").text).to end_with(
      "Après la séance du 10 novembre 2026, aucun de leurs 1 agents n'en détenait. Aucun n'en a acheté pour l'instant."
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

  it "does not count a position that was sold" do
    buy(opus, panw, status: "closed")
    decide(opus, on: today, picks: [[panw, "Up."]])

    expect(section.at("p").text).to include("none of their 1 agents held it. They have bought it 1 time")
  end

  it "is left out once the last pick is more than two weeks old" do
    decide(opus, on: today - 15, picks: [[panw, "Old."]])

    expect(section).to be_nil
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
end
