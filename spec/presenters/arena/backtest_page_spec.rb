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
      create(:arena_backtest, :succeeded, benchmark_symbol: "SPY",
                                          benchmark: [["2025-03-03", 100_000.0], ["2025-03-28", 108_000.0]])
    end

    it "draws buy-and-hold beside the strategy on the same days" do
      datasets = page_for(backtest).chart_data[:datasets]

      expect(datasets.pluck(:label)).to eq(["Momentum Rider", "SPY buy and hold (no fees)"])
      expect(datasets.last[:data]).to eq([100_000.0, 108_000.0])
    end

    it "sums up what the same $100k became held in the benchmark" do
      expect(page_for(backtest)).to have_attributes(benchmark_final_value: 108_000.0, benchmark_return_pct: 8.0)
    end

    context "with a benchmark that had no price on the first day" do
      it "draws the strategy alone and says why" do
        page = page_for(create(:arena_backtest, :succeeded, benchmark_symbol: "SPY", benchmark: []))

        expect(page.chart_data[:datasets].size).to eq(1)
        expect(page.benchmark_note).to eq("SPY has no price on March 03, 2025, so this run has no benchmark.")
      end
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

    it "hands a run without costs to a private agent form, as a public agent pays them" do
      backtest.update!(config: backtest.config.merge("frictionless" => true))

      expect(page_for(backtest, viewer: owner).enter_arena_params).to include(public: "0", frictionless: "1")
    end

    it "offers nothing to another viewer" do
      expect(page_for(backtest, viewer: create(:user, :pro)).enter_arena_params).to be_nil
    end

    it "offers nothing to an owner who cannot create agents" do
      backtest.update!(user: create(:user))

      expect(page_for(backtest, viewer: backtest.user).enter_arena_params).to be_nil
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
