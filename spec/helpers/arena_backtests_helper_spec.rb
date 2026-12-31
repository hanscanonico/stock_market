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

  it "calls the two amounts about the same rather than give a gap that means little" do
    page = instance_double(Arena::BacktestPage, lead: 123_370, verdict: :level, benchmark_symbol: "NVDA", final_value: 5_390_183,
                                                benchmark_final_value: 5_266_813)

    expect(helper.arena_backtest_verdict(page)).to eq("$100,000 became $5,390,183, about as much as holding Nvidia, which became $5,266,813.")
  end

  it "says which of the two fell more on the way, as the falls are shown" do
    said = [[-47.53, -66.34], [-20, 0], [-33.72, -34.4], [-0.3, -20], [nil, nil]].map do |own, held|
      page = instance_double(Arena::BacktestPage, max_drawdown: own, benchmark_max_drawdown: held, benchmark_symbol: "NVDA")
      helper.arena_fall_verdict(page)
    end

    expect(said).to eq(["It fell less on the way: down 48% from a high at worst, against 66% for holding Nvidia.",
                        "It fell more on the way: down 20% from a high at worst, against 0% for holding Nvidia.",
                        "It fell as much on the way: down 34% from a high at worst, like holding Nvidia.", nil, nil])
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
    def late_starts(**given)
      late = instance_double(Arena::LateStarts, low: 90_000, high: 130_000, days: 20, count: 4, verdicts: nil, far_apart?: false,
                                                **given)
      helper.arena_late_starts(instance_double(Arena::BacktestPage, late_starts: late, benchmark_symbol: "NVDA"))
    end

    it "gives a range, or a single amount if every start ended with the same one", :aggregate_failures do
      expect(late_starts).to include("between $90,000 and $130,000")
      expect(late_starts(low: 64_655.1, high: 64_655.3))
        .to eq("Started up to 20 days later, the same rules ended with $64,655 every time.")
    end

    it "says how often they made more than holding from the same day" do
      said = [%i[behind behind behind behind], %i[level level level level], %i[level behind behind level],
              %i[behind ahead level behind], %i[ahead ahead level behind], %i[ahead ahead ahead ahead]].map do |verdicts|
        late_starts(verdicts: verdicts).split(". ").last
      end

      expect(said).to eq(["Each time, that was less than holding Nvidia from the same day.",
                          "Each time, that was about as much as holding Nvidia from the same day.",
                          "Not once was that clearly more than holding Nvidia from the same day.",
                          "Once out of 4, that was more than holding Nvidia from the same day.",
                          "2 times out of 4, that was more than holding Nvidia from the same day.",
                          "Each time, that was more than holding Nvidia from the same day."])
    end

    it "calls it luck once a few days change the result by a lot" do
      expect(late_starts(verdicts: %i[ahead ahead ahead ahead], far_apart?: true))
        .to end_with("from the same day. A range that wide, for so small a change of dates, shows how much luck is in the result.")
    end
  end

  it "names what was held as a sentence would, and by its ticker without a better name" do
    expect(["SPY", "GC=F", "KO"].map { helper.arena_held_name(it) }).to eq(["the S&P 500 (SPY)", "gold", "KO"])
  end

  describe "the versions tried" do
    def versions(count, beaten: nil, symbols: ["NVDA"])
      if beaten
        dates = Arena::RandomDates.new(random_beaten_pct: beaten, random_low_value: 1, random_median_value: 2, random_high_value: 3)
      end
      Arena::Versions.new(count: count, random_dates: dates, symbols: symbols)
    end

    it "rounds the chance up, under 1% to the tenth of a point and the others to the point", :aggregate_failures do
      expect(helper.arena_versions_line(versions(2, beaten: 100), owner: true)).to end_with("the best of 2 versions would do that up to 0.2% of the time.")
      expect(helper.arena_versions_line(versions(9, beaten: 100), owner: true)).to end_with("up to 0.9% of the time.")
      expect(helper.arena_versions_line(versions(11, beaten: 100), owner: true)).to end_with("up to 2% of the time.")
      expect(helper.arena_versions_line(versions(12, beaten: 95), owner: false))
        .to eq("This is one of 12 versions its author tested on Nvidia over some or all of the same years. It did better " \
               "than 95% of random dates. With no skill at all, the best of 12 versions would do that up to 47% of the time.")
    end

    it "says almost always rather than up to 100%" do
      expect(helper.arena_versions_line(versions(50, beaten: 60), owner: true))
        .to end_with("the best of 50 versions would do that almost always.")
    end

    it "names a list by its size" do
      expect(helper.arena_versions_line(versions(3, symbols: %w[AAPL NVDA]), owner: true))
        .to eq("This is one of 3 versions you tested on these 2 assets over some or all of the same years.")
    end

    it "keeps the general warning under a comparison unless it can say what luck gives", :aggregate_failures do
      general = "Among many versions tried on the same years, the best one is partly lucky."
      expect(helper.arena_versions_comparison(nil)).to start_with(general)
      expect(helper.arena_versions_comparison(versions(3, beaten: 40))).to start_with("This is one of 3 versions you tested").and include(general)
      expect(helper.arena_versions_comparison(versions(3, beaten: 96))).to include("up to 12% of the time.").and(satisfy { |said| said.exclude?(general) })
    end
  end
end
