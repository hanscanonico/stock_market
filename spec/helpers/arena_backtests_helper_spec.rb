# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaBacktestsHelper do
  it "says how far apart two amounts are to the dollar, as they are shown", :aggregate_failures do
    page = instance_double(Arena::BacktestPage, lead: -340_739.4, verdict: :behind, benchmark_symbol: "SPY", max_drawdown: -17.5,
                                                final_value: 347_417.4, benchmark_final_value: 688_156.8,
                                                untouched: Arena::BacktestPage::Untouched.new(points: [["2007-06-01", 100_000], ["2026-12-24", 370_058.8]]))

    expect(helper.arena_backtest_verdict(page)).to eq("$100,000 became $347,417: $340,740 less than simply holding SPY, which became $688,157.")
    expect(helper.arena_untouched_check(page)).to start_with("Never rebalanced, the same mix would have become $370,059: $22,642 more.")
  end

  describe "#arena_late_starts" do
    it "gives a range, or a single amount if every start ended with the same one", :aggregate_failures do
      expect(helper.arena_late_starts(low: 90_000, high: 130_000, days: 20)).to include("between $90,000 and $130,000")
      expect(helper.arena_late_starts(low: 64_655.1, high: 64_655.3, days: 20))
        .to eq("Started up to 20 days later, the same rules ended with $64,655 every time.")
    end
  end
end
