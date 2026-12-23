# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::StrategyPicks do
  subject(:picks) { described_class.build }

  let(:monday) { Date.new(2026, 11, 2) }
  let(:rising) { asset(:stock, "PANW", 50, 55) }
  let(:falling) { asset(:stock, "NET", 50, 45) }

  before do
    stub_const("#{described_class}::MIN_MEASURED", 2)
    asset(:etf, "SPY", 100, 101)
  end

  def asset(type, symbol, *closes)
    create(type, symbol: symbol).tap do |created|
      closes.each_with_index { |price, day| create(:stock_value, asset: created, date: monday + day, base_price: price) }
    end
  end

  def buy(strategy, *assets, horizon: "week", **agent)
    playing = create(:arena_agent, strategy_key: strategy, horizon: horizon, **agent)
    round = create(:arena_round, agent: playing, horizon: horizon, started_on: monday, ends_on: monday + 6)
    assets.each { |bought| create(:arena_position, round: round, asset: bought, entry_date: monday) }
    playing
  end

  def shares = picks.rows.to_h { |row| [row.strategy_key, row.beat_pct] }

  it "ranks the strategies by the share of their purchases that did better than the S&P 500", :aggregate_failures do
    buy("random_monkey", rising, falling)
    buy("momentum_5d", falling, falling)
    buy("all_weather", rising, rising)

    expect(shares.to_a).to eq([["all_weather", 100], ["random_monkey", 50], ["momentum_5d", 0]])
    expect(picks.rows.map { |row| row.gap.round(2) }).to eq([9, -1, -11])
    expect(picks.ahead.map(&:strategy_key)).to eq(["all_weather"])
    expect(picks).to have_attributes(any?: true, measured: 6, since: monday)
  end

  it "adds up the rounds of every length, and links the agent that plays the shortest", :aggregate_failures do
    buy("random_monkey", rising, falling, horizon: "month")
    weekly = buy("random_monkey", falling, falling)

    expect(shares).to eq("random_monkey" => 25)
    expect(picks.rows.sole.agent).to eq(weekly)
  end

  it "keeps the purchases of a retired strategy without linking its agent" do
    buy("random_monkey", rising, falling, active: false)

    expect(picks.rows.sole).to have_attributes(measured: 2, agent: nil)
  end

  it "leaves out the agents of users and the strategies with too few purchases" do
    buy("random_monkey", rising, falling)
    buy("all_weather", rising, rising, user: create(:user, :pro))
    buy("crypto_degen", rising)

    expect(shares.keys).to eq(["random_monkey"])
  end

  it "has nothing to show without the agent that picks at random" do
    buy("all_weather", rising, rising)

    expect(picks).not_to be_any
  end
end
