# frozen_string_literal: true

require "rails_helper"

RSpec.describe SharePictures::BacktestPicture do
  let(:view) { ApplicationController.helpers }
  let(:backtest) do
    create(:arena_backtest, :succeeded, name: "<b>Sell</b> everything & run", final_value: 80_000, total_return_pct: -20,
                                        benchmark_return_pct: 35, benchmark_symbol: "SPY",
                                        equity: [["2025-03-03", 100_000.0], ["2025-03-28", 80_000.0]],
                                        benchmark: [["2025-03-03", 100_000.0], ["2025-03-28", 135_000.0]])
  end

  def card(locale: :en) = I18n.with_locale(locale) { described_class.find(token: backtest.token).card(view) }

  it "shows a loss beside simply holding, both alike, and never the name its owner gave it", :aggregate_failures do
    expect(card.figures.map { |figure| [figure.label, figure.value, figure.tone] })
      .to eq([["The strategy", "−20.0%", "negative"], ["Simply holding the S&P 500 (SPY)", "+35.0%", "positive"]])
    expect(card.subtitle).to eq("$100,000 became $80,000: $55,000 less than simply holding the S&P 500 (SPY), which became $135,000.")
    expect(card.dates).to eq("Mar 3, 2025 to Mar 28, 2025")
    expect(card.chart.lines.map { |line| line.points.last.last }).to eq([80_000.0, 135_000.0])
    expect(card.figures.map(&:color)).to eq([Arena::LineChart::AGENT_COLOR, Arena::LineChart::BENCHMARK_COLOR])
    expect(card.chart).to have_attributes(from: "Mar 3, 2025", to: "Mar 28, 2025", log: true, baseline: Arena::Backtest::STAKE)
    expect(card.to_h.values.flatten.join(" ")).not_to include("Sell")
  end

  it "writes it in French" do
    expect(card(locale: :fr).figures.map(&:label)).to eq(["La stratégie", "Conserver simplement le S&P 500 (SPY)"])
  end

  it "draws nothing from a single day" do
    backtest.update!(equity: [["2025-03-03", 100_000.0]], benchmark: [["2025-03-03", 100_000.0]])

    expect(card).to be_nil
  end

  it "keeps a test that is running or failed out" do
    backtest.update!(status: "running")

    expect(described_class.find(token: backtest.token)).to be_nil
  end

  it "keeps its address, whose figures never move" do
    expect(described_class.find(token: backtest.token).version).to eq("1.#{backtest.finished_at.to_i}")
  end
end
