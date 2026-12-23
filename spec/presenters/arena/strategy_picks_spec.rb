# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::StrategyPicks do
  subject(:picks) { described_class.build }

  let(:monday) { Date.new(2026, 11, 2) }
  let(:rising) { asset(:stock, "PANW", 50, 55) }
  let(:falling) { asset(:stock, "NET", 50, 45) }
  let(:flat) { asset(:stock, "KO", 50, 50) }

  let!(:index) { asset(:etf, "SPY", 100, 101) }

  before { stub_const("#{described_class}::MIN_MEASURED", 2) }

  def asset(type, symbol, *closes)
    create(type, symbol: symbol).tap do |created|
      closes.each_with_index { |price, day| create(:stock_value, asset: created, date: monday + day, base_price: price) }
    end
  end

  def buy(strategy, *assets, horizon: "week", day: 0, **agent)
    playing = create(:arena_agent, strategy_key: strategy, horizon: horizon, **agent)
    round = create(:arena_round, agent: playing, horizon: horizon, started_on: monday, ends_on: monday + 6)
    assets.each { |bought| create(:arena_position, round: round, asset: bought, entry_date: monday + day) }
    playing
  end

  def shares = picks.rows.to_h { |row| [row.strategy_key, row.beat_pct] }

  it "ranks the strategies by the share of their purchases that did better than the S&P 500", :aggregate_failures do
    buy("random_monkey", rising, falling)
    buy("momentum_5d", falling, flat)
    buy("all_weather", rising, asset(:stock, "MSFT", 50, 55))

    expect(shares.to_a).to eq([["all_weather", 100], ["random_monkey", 50], ["momentum_5d", 0]])
    expect(picks.rows.map { |row| row.gap.round(2) }).to eq([9, -1, -6])
    expect(picks.ahead.map(&:strategy_key)).to eq(["all_weather"])
    expect(picks).to have_attributes(any?: true, measured: 6, since: monday)
  end

  it "adds up the rounds of every length, and links the agent that plays the shortest", :aggregate_failures do
    buy("random_monkey", rising, falling, horizon: "month")
    weekly = buy("random_monkey", flat, asset(:stock, "PEP", 50, 45))

    expect(shares).to eq("random_monkey" => 25)
    expect(picks.rows.sole.agent).to eq(weekly)
  end

  it "counts a purchase once if rounds of several lengths made it over the same days" do
    %w[week month].each { |horizon| buy("random_monkey", rising, horizon: horizon) }
    buy("random_monkey", falling, horizon: "year")

    expect(picks.rows.sole).to have_attributes(measured: 2, beat: 1)
  end

  it "puts nobody ahead on an equal share, and never counts the S&P 500 as doing better than itself", :aggregate_failures do
    buy("random_monkey", index, falling, rising, flat)
    buy("all_weather", rising, flat, falling, asset(:stock, "PEP", 50, 50))

    expect(shares).to eq("random_monkey" => 25, "all_weather" => 25)
    expect(picks.ahead).to be_empty
  end

  it "puts nobody ahead on a difference that the rounded shares hide" do
    allow(Arena::StrategyOutcomesService).to receive(:call).and_return(
      { "random_monkey" => 476, "all_weather" => 484 }.map do |key, beat|
        Arena::StrategyOutcomesService::Row.new(strategy_key: key, measured: 1000, beat: beat, gap: 0, since: monday)
      end
    )

    expect(picks.ahead).to be_empty
  end

  it "dates the record from the first purchase of any strategy" do
    [rising, falling, index].each { |bought| create(:stock_value, asset: bought, date: monday + 2, base_price: 60) }
    buy("random_monkey", rising, falling, day: 1)
    buy("all_weather", rising, day: 1)
    buy("all_weather", falling, horizon: "month")

    expect(picks.since).to eq(monday)
  end

  it "keeps the purchases of a retired strategy without linking its agent" do
    buy("random_monkey", rising, falling, active: false)

    expect(picks.rows.sole).to have_attributes(measured: 2, agent: nil)
  end

  it "leaves out the agents of users, unlisted ones and the strategies with too few purchases" do
    buy("random_monkey", rising, falling)
    buy("all_weather", rising, flat, user: create(:user, :pro))
    buy("goldbug", rising, flat, public: false, horizon: "continuous")
    buy("crypto_degen", rising)

    expect(shares.keys).to eq(["random_monkey"])
  end

  it "has nothing to show without the agent that picks at random" do
    buy("all_weather", rising, flat)

    expect(picks).not_to be_any
  end
end
