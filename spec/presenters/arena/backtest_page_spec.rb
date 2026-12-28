# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::BacktestPage do
  let(:owner) { create(:user) }

  def page_for(backtest, viewer: nil)
    described_class.build(token: backtest.token, viewer: viewer, ability: Ability.new(viewer))
  end

  describe "#average_round_pct" do
    it "withholds the average under five settled rounds, as the leaderboard does" do
      backtest = create(:arena_backtest, :succeeded, rounds_count: 4, average_round_pct: 3)

      expect(page_for(backtest).average_round_pct).to be_nil
    end

    it "shows it from five settled rounds" do
      backtest = create(:arena_backtest, :succeeded, rounds_count: 5, winning_rounds_count: 4, average_round_pct: 3)

      expect(page_for(backtest)).to have_attributes(average_round_pct: 3, win_rate_pct: 80.0)
    end
  end

  describe "the benchmark" do
    let(:backtest) do
      create(:arena_backtest, :succeeded, benchmark_symbol: "SPY", benchmark_return_pct: 8,
                                          benchmark: [["2025-03-03", 100_000.0], ["2025-03-28", 108_000.0]])
    end

    it "draws buy-and-hold beside the strategy on the same days" do
      datasets = page_for(backtest).chart_data[:datasets]

      expect(datasets.pluck(:label, :name)).to eq([["Momentum Rider"] * 2, ["SPY buy and hold (no fees)", "Holding SPY"]])
      expect(datasets.last[:data]).to eq([100_000.0, 108_000.0])
    end

    it "sums up what the same $100k became held in the benchmark" do
      expect(page_for(backtest)).to have_attributes(benchmark_final_value: 108_000.0, benchmark_return_pct: 8.0)
    end

    context "with a benchmark that had no price on the first day" do
      it "draws the strategy alone and says why" do
        page = page_for(create(:arena_backtest, :succeeded, benchmark_symbol: "SPY", benchmark: []))

        expect(page.chart_data[:datasets].size).to eq(1)
        expect(page.benchmark_note).to eq("SPY has no price on March 3, 2025, so this run has no benchmark.")
      end
    end
  end

  describe "the equal split of its list" do
    def page_with(final_value:, even_split:, size: 40)
      page_for(create(:arena_backtest, :succeeded,
                      final_value: final_value, benchmark_symbol: "SPY", even_split_size: size,
                      benchmark: [["2025-03-03", 100_000.0], ["2025-03-28", 108_000.0]],
                      even_split: [["2025-03-03", 100_000.0], ["2025-03-28", even_split]]))
    end

    it "says whether the rules did better than their list, and than the benchmark" do
      aggregate_failures do
        expect(page_with(final_value: 112_000, even_split: 110_000.0).even_split_verdict).to eq(:beaten)
        expect(page_with(final_value: 112_000, even_split: 150_000.0).even_split_verdict).to eq(:list_did_it)
        expect(page_with(final_value: 105_000, even_split: 150_000.0).even_split_verdict).to eq(:missed)
        expect(page_with(final_value: 105_000, even_split: 101_000.0).even_split_verdict).to eq(:list_fell_short)
        expect(page_for(create(:arena_backtest, :succeeded)).even_split_verdict).to be_nil
        expect(page_with(final_value: 112_000, even_split: 105_000.0, size: 1).even_split_verdict).to be_nil
      end
    end

    it "gives its worst drop, unless it is priced on fewer days than the strategy", :aggregate_failures do
      days = %w[2025-03-03 2025-03-07 2025-03-28]
      daily, weekly = [days, days.values_at(0, 2)].map do |priced|
        page_for(create(:arena_backtest, :succeeded, equity: days.zip([100_000.0, 60_000.0, 112_000.0]), even_split_size: 4,
                                                     even_split: priced.zip([100_000.0, 75_000.0, 110_000.0])))
      end

      expect(daily.even_split_max_drawdown).to eq(-25.0)
      expect(weekly.even_split_max_drawdown).to be_nil
      expect(page_for(create(:arena_backtest, :succeeded)).even_split_max_drawdown).to be_nil
    end

    it "is a third line on the chart" do
      datasets = page_with(final_value: 112_000, even_split: 110_000.0).chart_data[:datasets]

      expect(datasets.last).to include(label: "Equal split of its list (40)", name: "Equal split", data: [100_000.0, 110_000.0])
    end
  end

  describe "#late_starts" do
    it "gives the range the same rules ended in, and how late the last start was" do
      backtest = create(:arena_backtest, :succeeded, late_starts: [["2025-03-08", 90_000.0], ["2025-03-13", 130_000.0],
                                                                   ["2025-03-23", 110_000.0]])

      expect(page_for(backtest).late_starts).to eq(low: 90_000, high: 130_000, days: 20)
      expect(page_for(create(:arena_backtest, :succeeded)).late_starts).to be_nil
    end
  end

  it "reads the days from which the strategy could choose its late assets, one of them never", :aggregate_failures do
    stored = create(:arena_backtest, :succeeded, late_assets: [["VEU", "2008-03-10"], ["DBC", nil]])

    expect(page_for(stored).late_assets).to eq([["VEU", Date.new(2008, 3, 10)], ["DBC", nil]])
    expect(page_for(create(:arena_backtest, :succeeded)).late_assets).to be_empty
  end

  describe "a run without rounds" do
    let(:backtest) do
      create(:arena_backtest, :succeeded, horizon: "continuous", starts_on: Date.new(2023, 7, 3), ends_on: Date.new(2025, 6, 30),
                                          equity: [["2023-07-03", 100_000.0], ["2023-12-29", 120_000.0], ["2024-12-31", 90_000.0],
                                                   ["2025-06-30", 144_000.0]],
                                          benchmark: [["2023-07-03", 100_000.0], ["2023-12-29", 110_000.0],
                                                      ["2024-12-31", 121_000.0], ["2025-06-30", 121_000.0]])
    end

    it "is told year by year, newest first, against the benchmark" do
      years = page_for(backtest).years.map { |year| [year.year, year.return_pct, year.benchmark_return_pct, year.edge_pct] }

      expect(years).to eq([[2025, 60, 0, 60], [2024, -25, 10, -35], [2023, 20, 10, 10]])
    end

    it "gives the yearly rate and the deepest fall" do
      expect(page_for(backtest)).to have_attributes(annual_return_pct: 20.08, max_drawdown: -25.0)
    end
  end

  describe "#rerun_params" do
    let(:backtest) do
      create(:arena_backtest, :succeeded, user: owner, data_through: Date.new(2025, 3, 28), through_latest: true)
    end

    it "offers its owner the same settings and start once newer prices exist" do
      seed_asset_values(create(:stock), [Date.new(2025, 3, 31), Date.new(2025, 4, 1)])

      expect(page_for(backtest, viewer: owner).rerun_params)
        .to eq(strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 2, "lookback" => 5 },
               starts_on: "2025-03-03")
    end

    it "offers nothing while the run already saw the newest bar" do
      seed_asset_values(create(:stock), [Date.new(2025, 3, 27), Date.new(2025, 3, 28)])

      expect(page_for(backtest, viewer: owner).rerun_params).to be_nil
    end

    it "offers nothing for a window that ended in the past, nor to another viewer" do
      seed_asset_values(create(:stock), [Date.new(2025, 3, 31), Date.new(2025, 4, 1)])
      backtest.update!(through_latest: false)

      expect(page_for(backtest, viewer: owner).rerun_params).to be_nil
      expect(page_for(create(:arena_backtest, :succeeded, through_latest: true), viewer: owner).rerun_params).to be_nil
    end
  end

  describe "#enter_arena_params" do
    let(:owner) { create(:user, :pro) }
    let(:backtest) { create(:arena_backtest, :succeeded, user: owner) }

    it "hands the owner's settings to a public agent form" do
      expect(page_for(backtest, viewer: owner).enter_arena_params)
        .to eq(strategy_key: "momentum_5d", horizon: "week", public: "1", config: { "top_n" => 2, "lookback" => 5 })
    end

    it "hands the chosen assets over in a form the address can carry" do
      create(:stock, symbol: "NVDA", asset_values_count: 2)
      rule = { "indicator_kind" => "rsi", "period" => 14, "output" => "value", "comparator" => "is_below", "threshold" => 30.0 }
      backtest.update!(strategy_key: "custom_rules", config: { "top_n" => 1, "symbols" => ["NVDA"], "buy" => [rule] })

      expect(page_for(backtest, viewer: owner).enter_arena_params[:config])
        .to include("symbols" => ["NVDA"], "buy" => { "0" => rule })
    end

    it "hands a run without costs to a private agent form, as a public agent pays them" do
      backtest.update!(config: backtest.config.merge("frictionless" => true))

      expect(page_for(backtest, viewer: owner).enter_arena_params).to include(public: "0", frictionless: "1")
    end

    it "hands a free owner's round-based run to a private agent form, as only Pro publishes" do
      free = create(:user)
      backtest.update!(user: free, horizon: "two_weeks")

      expect(page_for(backtest, viewer: free).enter_arena_params).to include(public: "0", horizon: "two_weeks")
    end

    it "offers nothing to another viewer" do
      expect(page_for(backtest, viewer: create(:user, :pro)).enter_arena_params).to be_nil
    end

    it "offers Pro, not the form, to a free owner whose one agent is running" do
      free = create(:arena_agent, :private_agent, user: create(:user)).user
      backtest.update!(user: free)

      expect(page_for(backtest, viewer: free)).to have_attributes(enter_arena_params: nil, upgrade_to_enter_arena?: true)
      expect(page_for(backtest, viewer: owner).upgrade_to_enter_arena?).to be(false)
    end
  end

  describe "#failed?" do
    it "reports a run whose worker died mid-run as failed, not running" do
      backtest = create(:arena_backtest, status: "running")
      backtest.update_columns(updated_at: 4.hours.ago)

      expect(page_for(backtest)).to have_attributes(failed?: true, running?: false)
    end
  end
end
