# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SameFallJob do
  def blank(test) = test.tap { test.update_columns(same_fall_share_pct: nil, same_fall_value: nil) }

  it "works out the mix of each test stored without it, from its own series", :aggregate_failures do
    calmer = blank(create(:arena_backtest, :calmer))
    fell_more = create(:arena_backtest, :calmer, equity: [["2024-01-02", 100_000.0], ["2024-07-01", 40_000.0], ["2026-01-02", 104_000.0]])

    described_class.perform_now

    expect(calmer.reload.same_fall_share_pct).to be_within(0.001).of(40)
    expect(calmer.same_fall_value).to eq(108_400)
    expect(fell_more.reload.same_fall_share_pct).to be_nil
  end

  it "finds nothing left on a second run" do
    blank(create(:arena_backtest, :calmer))
    described_class.perform_now

    expect { described_class.perform_now }.not_to(change { Arena::Backtest.pick(:updated_at, :same_fall_value) })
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

      described_class.perform_now

      expect(calmer.reload.same_fall_share_pct).to be_within(0.001).of(40)
      expect(calmer.same_fall_value).to eq(96_000) # 40% of 90,000 and 60,000 in cash
    end

    it "leaves a result whose holding no longer matches its own to the weekly renewal" do
      other = result(holding_max_drawdown_pct: -45)

      described_class.perform_now

      expect(other.reload.same_fall_share_pct).to be_nil
    end
  end
end
