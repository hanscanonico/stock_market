# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SameFallJob do
  include ActiveJob::TestHelper

  def blank(test) = test.tap { test.update_columns(same_fall_share_pct: nil, same_fall_value: nil) }

  def fill = perform_enqueued_jobs { described_class.perform_later }

  it "works out the mix of each test stored without it, from its own series", :aggregate_failures do
    calmer = blank(create(:arena_backtest, :calmer))
    fell_more = create(:arena_backtest, :calmer, equity: [["2024-01-02", 100_000.0], ["2024-07-01", 40_000.0], ["2026-01-02", 104_000.0]])

    fill

    expect(calmer.reload.same_fall_share_pct).to be_within(0.001).of(40)
    expect(calmer.same_fall_value).to eq(108_400)
    expect(fell_more.reload.same_fall_share_pct).to be_nil
  end

  it "finds nothing left on a second run" do
    blank(create(:arena_backtest, :calmer))
    fill

    expect { fill }.not_to(change { Arena::Backtest.pick(:updated_at, :same_fall_value) })
  end

  it "fills a few tests at a time, each batch queuing the next behind the members' tests", :aggregate_failures do
    tests = Array.new(described_class::TESTS + 1) { blank(create(:arena_backtest, :calmer)) }

    described_class.perform_now

    expect(tests.map { it.reload.same_fall_value }.compact.size).to eq(described_class::TESTS)
    expect(described_class).to have_been_enqueued.with("tests", tests[-2].id).at_priority(40)
    expect(Arena::BacktestJob.new.priority.to_i).to be < 40
  end

  it "gives a test stored with its benchmark's fall rounded the mix the due scope expects" do
    nearly = create(:arena_backtest, :calmer, benchmark: [["2024-01-02", 100_000.0], ["2024-07-01", 80_004.0], ["2026-01-02", 121_000.0]])
    nearly.update_columns(max_drawdown_pct: -19.999, benchmark_max_drawdown_pct: -20.0, same_fall_share_pct: nil, same_fall_value: nil)

    expect { fill }.to change { Arena::Backtest.same_fall_due.count }.from(1).to(0)
  end

  describe "the tests on every stock" do
    let(:days) { (Date.new(2025, 1, 6)..Date.new(2025, 1, 10)).to_a }

    # Holding KO falls 50%, then comes back to 90,000.
    before do
      ko = create(:stock, symbol: "KO")
      days.zip([100, 80, 50, 70, 90]) { |date, close| create(:stock_value, asset: ko, date: date, base_price: close) }
    end

    def result(**fields)
      create(:arena_stock_result, starts_on: days.first, data_through: days.last, max_drawdown_pct: -20,
                                  holding_value: 90_000, holding_max_drawdown_pct: -50, **fields)
    end

    it "measures holding each stock over the days the study traded on", :aggregate_failures do
      calmer = result

      fill

      expect(calmer.reload.same_fall_share_pct).to be_within(0.001).of(40)
      expect(calmer.same_fall_value).to eq(96_000) # 40% of 90,000 and 60,000 in cash
    end

    it "goes through the stocks a few at a time, and stops" do
      symbols = Array.new(described_class::SYMBOLS + 1) { |index| "S#{index.to_s.rjust(2, '0')}" }
      symbols.each { |symbol| result(example_symbol: symbol) }

      perform_enqueued_jobs { described_class.perform_later("stocks") }

      expect(performed_jobs.pluck("arguments")).to eq([["stocks"], ["stocks", symbols[-2]], ["stocks", symbols.last]])
    end

    it "leaves a result whose holding no longer matches its own to the weekly renewal" do
      other = result(holding_max_drawdown_pct: -45)

      fill

      expect(other.reload.same_fall_share_pct).to be_nil
    end
  end
end
