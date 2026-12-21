# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ReplayService do
  let(:starts_on) { Date.new(2025, 3, 3) }
  let(:ends_on) { Date.new(2025, 3, 28) }
  let(:agent) { Arena::Agent.new(strategy_key: "momentum_5d", horizon: "week", public: true, config: { "top_n" => 2 }) }

  def seed_stocks(through:)
    dates = (Date.new(2025, 2, 3)..through).reject { |date| date.saturday? || date.sunday? }
    Array.new(4) do |n|
      seed_asset_values(create(:stock, symbol: "S#{n}"), dates) do |_date, i|
        close = 100 + (i * (n + 1) * 0.5) + (((i + n).odd? ? 1 : -1) * n)
        { open: close, close: close }
      end
    end
  end

  def trades(run)
    run.rounds.flat_map { |round| round.trades.map(&:to_h) }
  end

  it "chains one weekly round per calendar week over the window, writing nothing" do
    seed_stocks(through: ends_on)

    run = nil
    expect { run = described_class.call(agent: agent, starts_on: starts_on, ends_on: ends_on) }
      .not_to(change { [Arena::Round.count, Arena::Trade.count, Arena::Position.count, Arena::Snapshot.count] })

    expect(run.rounds.map(&:started_on)).to eq([Date.new(2025, 3, 3), Date.new(2025, 3, 10),
                                                Date.new(2025, 3, 17), Date.new(2025, 3, 24)])
    expect(run.settled_rounds.size).to eq(3)
    expect(run.data_through).to eq(ends_on)
  end

  it "leaves a saved agent's rounds untouched, so saving it again writes none of the replay" do
    seed_stocks(through: ends_on)
    saved = create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 2 })

    described_class.call(agent: saved, starts_on: starts_on, ends_on: ends_on)
    saved.update!(name: "Renamed")

    expect(saved.rounds.target).to be_empty
    expect(Arena::Round.count).to eq(0)
  end

  describe "later starts" do
    let(:starts_on) { Date.new(2025, 1, 2) }
    let(:ends_on) { Date.new(2026, 1, 9) }
    let(:rules) do
      { "buy" => [{ "indicator_kind" => "sma", "period" => "20", "output" => "value", "comparator" => "is_above", "threshold" => "1" }],
        "top_n" => 2 }
    end

    def replay(strategy_key: "custom_rules", horizon: "continuous", through: ends_on)
      agent = Arena::Agent.new(strategy_key: strategy_key, horizon: horizon, config: rules)
      described_class.call(agent: agent, starts_on: starts_on, ends_on: through)
    end

    before do
      dates = (Date.new(2024, 11, 1)..ends_on).reject { |date| date.saturday? || date.sunday? }
      2.times { |n| seed_asset_values(create(:stock, symbol: "S#{n}"), dates) { |_date, i| { open: 100 + i, close: 100 + i } } }
    end

    it "ends the same rules from four later days beside the run itself" do
      run = replay

      expect(run.late_starts.keys).to eq([5, 10, 15, 20].map { |days| run.equity[days].first })
      expect(run.late_starts.values).to eq(run.late_starts.values.sort.reverse)
      expect(run.late_starts.values).to all(be < run.equity.last.last)
    end

    it "is left out of short windows, rounds that restart and the house strategies" do
      aggregate_failures do
        expect(replay(through: Date.new(2025, 6, 2)).late_starts).to be_empty
        expect(replay(horizon: "month").late_starts).to be_empty
        expect(replay(strategy_key: "momentum_5d").late_starts).to be_empty
      end
    end
  end

  context "with a Claude agent" do
    it "refuses to replay it, since its picks come from the API, not from the rules" do
      claude = Arena::Agent.new(strategy_key: "claude_haiku", horizon: "week", public: true)

      expect { described_class.call(agent: claude, starts_on: starts_on, ends_on: ends_on) }
        .to raise_error(ArgumentError, /claude_haiku/)
    end
  end

  it "never reads a bar dated after the window's end" do
    stocks = seed_stocks(through: ends_on)
    before_more_bars = trades(described_class.call(agent: agent, starts_on: starts_on, ends_on: ends_on))

    stocks.each_with_index do |bars, n|
      create(:stock_value, asset: bars.first.asset, date: ends_on + 3, base_price: 1_000 * (4 - n))
    end
    after_more_bars = trades(described_class.call(agent: agent, starts_on: starts_on, ends_on: ends_on))

    expect(before_more_bars).not_to be_empty
    expect(after_more_bars).to eq(before_more_bars)
  end
end
