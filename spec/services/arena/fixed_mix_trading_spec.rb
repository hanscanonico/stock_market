# frozen_string_literal: true

require "rails_helper"

RSpec.describe "An agent that holds a fixed mix" do
  let(:agent) { agent_with("year", "SPY" => 50, "IEF" => 30, "BTC-USD" => 10) }
  let(:first_day) { Date.new(2025, 12, 15) }
  let(:new_year) { Date.new(2026, 1, 1) }
  let(:stocks) { create(:etf, symbol: "SPY") }
  let(:bonds) { create(:etf, symbol: "IEF") }
  let(:coin) { create(:crypto, symbol: "BTC-USD") }

  before do
    store(stocks, weekdays(first_day - 14, new_year - 1).index_with { |day| day < Date.new(2025, 12, 29) ? 100 : 200 })
    store(bonds, weekdays(first_day - 14, new_year - 1).index_with(50))
    store(coin, ((first_day - 14)..(new_year + 1)).index_with(1_000))
    store(stocks, new_year + 1 => 200)
    store(bonds, new_year + 1 => 50)
  end

  def agent_with(rebalance, **percents)
    create(:arena_agent, strategy_key: "fixed_mix", horizon: "continuous", public: false, user: create(:user),
                         config: mix_config(rebalance, percents))
  end

  def weekdays(from, to) = (from..to).select(&:on_weekday?)
  def store(asset, closes) = seed_asset_values(asset, closes.keys) { |day, i| { close: closes[day].to_f, volume: 1_000 + i } }
  def run(*days) = days.each { |day| Arena::DailyJob.new.send(:advance, agent.reload, day) }

  def round = agent.current_round

  # In percent of the whole.
  def shares_of_the_whole(on:)
    marks = Arena::Valuation.new(market: Arena::StoredMarket.new, on: on).marks(Arena::HoldingsService.call(round: round))
    whole = Arena::Valuation.sum(marks, cash: round.cash_balance)
    marks.to_h { |mark| [mark.position.asset.symbol, (mark.usd_value * 100 / whole).round(1)] }
  end

  it "buys the mix on its first day, and keeps the rest in cash", :aggregate_failures do
    run(first_day)

    expect(shares_of_the_whole(on: first_day)).to eq("SPY" => 50.0, "IEF" => 30.0, "BTC-USD" => 10.0)
    expect(round.cash_balance).to eq(10_000)
    expect(round.positions.pluck(:weight)).to contain_exactly(0.5, 0.3, 0.1)
  end

  context "with stocks that doubled by the end of the year" do
    before { run(first_day, first_day + 1, new_year - 1) }

    it "lets the mix drift until then" do
      expect(shares_of_the_whole(on: new_year - 1)).to include("SPY" => 66.7, "IEF" => 20.0)
    end

    it "waits for the first day of the year that all of it trades, then goes back to its percentages", :aggregate_failures do
      expect { run(new_year) }.not_to change(Arena::Trade, :count)

      run(new_year + 1)
      expect(shares_of_the_whole(on: new_year + 1)).to eq("SPY" => 50.0, "IEF" => 30.0, "BTC-USD" => 10.0)
      expect(round.trades.where(executed_on: new_year + 1).order(:id).map { |trade| [trade.asset.symbol, trade.side] })
        .to eq([%w[SPY sell], %w[IEF buy], %w[BTC-USD buy]])
    end

    it "keeps one holding of each asset, whose entry price is the average paid", :aggregate_failures do
      run(new_year + 1)
      kept, topped_up = %w[SPY IEF].map { |symbol| round.positions.find_by!(asset: Asset.find_by_symbol(symbol)) }

      expect(round.positions.count).to eq(3)
      expect(kept).to have_attributes(status: "open", entry_price: 100, entry_priced_on: first_day)
      expect(topped_up).to have_attributes(entry_date: first_day, entry_priced_on: new_year + 1, entry_price: 50, restated_from: 50)
      expect(kept.shares).to be_within(0.5).of(375)
    end

    it "changes nothing the second time a day is run" do
      run(new_year + 1)

      expect { run(new_year + 1) }.not_to(change { [round.reload.attributes.except("updated_at"), Arena::Trade.count] })
    end

    it "puts everything off until each price can be trusted again", :aggregate_failures do
      bonds.asset_values.find_by!(date: new_year + 1).update!(close: 5_000, high: 5_000)
      { stocks => 200, bonds => 50, coin => 1_000 }.each { |asset, close| store(asset, [new_year + 4, new_year + 5].index_with(close)) }

      expect { run(new_year + 1, new_year + 4) }.not_to change(Arena::Trade, :count)
      run(new_year + 5)
      expect(shares_of_the_whole(on: new_year + 5)).to include("SPY" => 50.0, "IEF" => 30.0)
    end
  end

  context "without a schedule" do
    let(:agent) { agent_with("never", "SPY" => 60, "IEF" => 40) }

    it "never trades again" do
      run(first_day)

      expect { run(new_year - 1, new_year + 1) }.not_to change(Arena::Trade, :count)
    end
  end

  context "with a part whose market has been closed for over a week" do
    before { bonds.asset_values.where(date: (first_day - 9)..(first_day + 3)).delete_all }

    it "leaves its part in cash, and buys it at its first close", :aggregate_failures do
      run(first_day)
      expect(shares_of_the_whole(on: first_day)).to eq("SPY" => 50.0, "BTC-USD" => 10.0)
      expect(round.cash_balance).to eq(40_000)

      run(first_day + 4)
      expect(shares_of_the_whole(on: first_day + 4)).to eq("SPY" => 50.0, "IEF" => 30.0, "BTC-USD" => 10.0)
    end
  end

  context "with a part delisted while its market trades on" do
    let(:agent) { agent_with("year", "SPY" => 60, "GONE" => 40) }
    let(:gone) { create(:stock, symbol: "GONE") }

    before do
      store(gone, weekdays(first_day - 14, first_day + 2).index_with(20))
      store(create(:stock, symbol: "KO"), weekdays(first_day - 14, new_year + 1).index_with(70))
      run(first_day, first_day + 11, new_year + 1)
    end

    it "sells it though the mix has no other share, and goes on with the rest", :aggregate_failures do
      expect(round.trades.side_sell.find_by!(asset: gone)).to have_attributes(price: 20, fee: 0, executed_on: first_day + 11)
      expect(shares_of_the_whole(on: new_year + 1)).to eq("SPY" => 60.0)
    end
  end

  context "with a part that is bought out for cash" do
    before do
      stub_const("AssetTakeover::REGISTRY", { "IEF" => AssetTakeover.new(symbol: "IEF", closed_on: Date.new(2025, 12, 22),
                                                                         cash_per_share: 60.to_d) })
      run(first_day, Date.new(2025, 12, 22), new_year + 1)
    end

    it "keeps what it was paid, and leaves that part in cash from then on", :aggregate_failures do
      expect(shares_of_the_whole(on: new_year + 1)).to eq("SPY" => 50.0, "BTC-USD" => 10.0)
      expect(round.trades.side_sell.find_by!(asset: bonds)).to have_attributes(price: 60, fee: 0)
    end
  end
end
