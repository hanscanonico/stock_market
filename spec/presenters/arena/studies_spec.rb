# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Studies do
  include ActiveSupport::Testing::TimeHelpers

  describe ".names" do
    studies = %w[portfolios rotations signals buy-and-hold stop-loss indicator-settings]

    def store_classics(*keys) = keys.each { |key| create(:arena_backtest, :classic, example_key: key) }

    def store(study)
      case study
      when "portfolios" then store_classics("sixty_forty", "permanent")
      when "rotations" then store_classics("dual_momentum", "stocks_or_bonds")
      when "signals"
        %w[SPY QQQ].each do |symbol|
          create(:arena_backtest, :example, example_symbol: symbol, sides: { "2025-03-10" => "buy" }, data_through: Date.new(2026, 12, 21))
        end
      when "buy-and-hold" then Arena::StockResult.strategies.each { |key| create(:arena_stock_result, example_key: key) }
      when "stop-loss" then create(:arena_exit_limit_result, :with_limits)
      when "indicator-settings" then create(:arena_setting_result, :with_moves)
      end
    end

    before do
      travel_to(Time.utc(2026, 12, 27, 23))
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      allow(Arena::StockResult).to receive(:stocks).and_return([:one])
      allow(Arena::ExitLimitResult).to receive(:examples).and_return([Arena::Example.find("golden_cross", "SPY")])
      allow(Arena::SettingResult).to receive(:examples).and_return([Arena::Example.find("200_day_average", "SPY")])
    end

    it "are those of the pages, which are built once", :aggregate_failures do
      studies.each { |study| store(study) }
      ready = described_class.pages.keys
      expect(described_class.names).to eq(ready).and include(*studies)

      allow(described_class).to receive(:pages)
      expect(described_class.names).to eq(ready)
      expect(described_class).not_to have_received(:pages)
    end

    studies.each do |study|
      it "gain #{study} as soon as its results are stored" do
        expect { store(study) }.to change { described_class.names.include?(study) }.from(false).to(true)
      end
    end

    it "lose the signals on the day their prices are a week old" do
      store("signals")

      expect { travel 2.hours }.to change { described_class.names.include?("signals") }.from(true).to(false)
    end

    it "lose the study of every stock while a new strategy waits for its tests" do
      store("buy-and-hold")
      strategies = [*Arena::RuleTemplate.all, Arena::RuleTemplate.default.with(key: "another")]

      expect { allow(Arena::RuleTemplate).to receive(:all).and_return(strategies) }
        .to change(described_class, :names).from(["buy-and-hold"]).to([])
    end
  end

  it "follows every kind of weekly result" do
    Rails.autoloaders.main.eager_load_namespace(Arena)
    kinds = ApplicationRecord.descendants.select { |model| model.include?(Arena::WeeklyResult) }

    expect(described_class::WEEKLY_RESULTS).to match_array(kinds)
  end
end
