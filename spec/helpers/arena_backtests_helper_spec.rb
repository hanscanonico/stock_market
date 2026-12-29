# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaBacktestsHelper do
  it "says how far apart two amounts are to the dollar, as they are shown", :aggregate_failures do
    page = instance_double(Arena::BacktestPage, lead: -340_739.4, verdict: :behind, benchmark_symbol: "SPY", max_drawdown: -17.5,
                                                final_value: 347_417.4, benchmark_final_value: 688_156.8,
                                                untouched: Arena::BacktestPage::Untouched.new(points: [["2007-06-01", 100_000], ["2026-12-24", 370_058.8]]))

    expect(helper.arena_backtest_verdict(page)).to eq("$100,000 became $347,417: $340,740 less than simply holding the S&P 500 (SPY), which became $688,157.")
    expect(helper.arena_untouched_check(page)).to start_with("Never rebalanced, the same mix would have become $370,059: $22,642 more.")
  end

  it "says which assets the strategy had to do without, and for how long", :aggregate_failures do
    one = [["VEU", Date.new(2008, 3, 10)]]
    three = [["AGG", Date.new(2003, 9, 30)], *one, ["DBC", nil]]

    expect(helper.arena_late_assets([])).to be_nil
    expect(helper.arena_late_assets(one))
      .to eq("The strategy had to do without one of its assets, for lack of past data: VEU until March 10, 2008.")
    expect(helper.arena_late_assets(three)).to eq("The strategy had to do without some of its assets, for lack of past data: " \
                                                  "AGG until September 30, 2003, VEU until March 10, 2008, and DBC to the end.")
    expect(I18n.with_locale(:fr) { helper.arena_late_assets(three) }.tr("\u00a0", " "))
      .to eq("La stratégie a dû se passer de certains de ses actifs, faute de données : " \
             "AGG jusqu'au 30 septembre 2003, VEU jusqu'au 10 mars 2008 et DBC jusqu'à la fin.")
  end

  describe "#arena_late_starts" do
    it "gives a range, or a single amount if every start ended with the same one", :aggregate_failures do
      expect(helper.arena_late_starts(low: 90_000, high: 130_000, days: 20)).to include("between $90,000 and $130,000")
      expect(helper.arena_late_starts(low: 64_655.1, high: 64_655.3, days: 20))
        .to eq("Started up to 20 days later, the same rules ended with $64,655 every time.")
    end
  end

  it "names what was held as a sentence would, and by its ticker without a better name" do
    expect(["SPY", "GC=F", "KO"].map { helper.arena_held_name(it) }).to eq(["the S&P 500 (SPY)", "gold", "KO"])
  end
end
