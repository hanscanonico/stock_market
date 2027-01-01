# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockPicksRaces::RaceService do
  include ActiveSupport::Testing::TimeHelpers

  subject(:race) { described_class.call(year: 2027, session: session) }

  let(:session) { Assets::GroupSession.new(%w[A B EU SPY] - AssetTakeover.symbols_closed_by(Date.current)) }
  let(:january) { %w[2027-01-04 2027-01-05 2027-01-06 2027-01-07 2027-01-08 2027-01-11 2027-01-12] }

  # TK is bought for $15 cash on January 5; FL stops trading after January 4; EU is quoted in euros.
  before do
    stub_race(year: 2027, symbols: %w[A B TK FL EU], members: %w[A B C D M1 M2 NP])
    stub_const("#{described_class}::SECTOR_FUNDS", %w[S1 S2])
    stub_const("#{described_class}::MEMBERS", 2)
    stub_const("StockPicksRaces::Draws::SIZE", 2)
    stub_const("AssetTakeover::REGISTRY",
               { "TK" => AssetTakeover.new(symbol: "TK", closed_on: Date.new(2027, 1, 5), cash_per_share: 15) })
    stub_dogs_lists({ 2027 => { members: %w[A B C D], yields: { "A" => 4.0, "C" => 3.0 } } }, size: 2)
  end

  # [end of 2025, Dec 30, Dec 31, then each 2027 day up to the last given], the last one repeated after.
  def seed(through:, ends: {}, **extra)
    closes = {
      "A" => [100, 150, 150, 165], "B" => [100, 80, 80, 72], "C" => [100, 110, 110, 99], "D" => [100, 90, 90, 90],
      "M1" => [100, 200, 200, 180], "M2" => [100, 85, 50, 60], "S1" => [100, 120, 120, 132], "S2" => [100, 95, 95, 85.5],
      "SPY" => [400, 440, 440, 462], "AGG" => [100, 100, 100, 102], "TK" => [10, 10, 10, 12], "FL" => [20, 20, 20, 10],
      "EU" => [100, 100, 100, 121], "EURUSD=X" => [1.0, 1.0, 1.0, 1.1]
    }.merge(extra)
    create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
    create(:stock, symbol: "EU", currency: "EUR")
    closes.each do |symbol, (before, dec30, dec31, last)|
      bars = { "2025-12-31" => before, "2026-12-30" => dec30, "2026-12-31" => dec31 }
      january.each { |day| bars[day] = last }
      bars["2027-01-04"] = last
      bars = bars.select { |day, _| day <= ends.fetch(symbol, through) }
      seed_dog(symbol, bars, factory: %w[SPY AGG S1 S2].include?(symbol) ? :etf : :stock)
    end
  end

  def change(key) = race.line(key).change.round(2)

  context "with the last close of 2026 still to come" do
    before do
      travel_to(Time.utc(2026, 12, 31, 18))
      seed(through: "2026-12-30")
    end

    it "lines up the rules at the newest close, and calls them provisional", :aggregate_failures do
      expect(race).to have_attributes(begun?: false, provisional: true, ranked_on: Date.new(2026, 12, 30), draws: nil)
      expect(race.line("best_members").holdings.map(&:symbol)).to eq(%w[M1 A])
      expect(race.line("worst_members").holdings.map(&:symbol)).to eq(%w[B M2])
      expect(race.line("pub_2027").change).to be_nil
    end
  end

  context "with the last close of 2026 stored, before the first session of 2027" do
    before do
      travel_to(Time.utc(2027, 1, 1, 12))
      seed(through: "2026-12-31")
    end

    it "sets the rules at that close and has nothing to rank yet", :aggregate_failures do
      expect(race).to have_attributes(begun?: false, provisional: false, ranked_on: Date.new(2026, 12, 31), days: [])
      expect(race.line("worst_members").holdings.map(&:symbol)).to eq(%w[M2 B])
      expect(race.line("best_sector").holdings.map(&:symbol)).to eq(%w[S1])
      expect(race.line("worst_sector").holdings.map(&:symbol)).to eq(%w[S2])
      expect(race.line("dogs").holdings.map(&:symbol)).to eq(%w[A C])
    end
  end

  context "in the middle of January" do
    before do
      travel_to(Time.utc(2027, 1, 13, 12))
      seed(through: "2027-01-12", ends: { "TK" => "2027-01-04", "FL" => "2027-01-04" })
    end

    it "counts each line from the last close of 2026, with a deal at its price and a failure at its last", :aggregate_failures do
      expect(race).to have_attributes(begun?: true, as_of: Date.new(2027, 1, 12), finished: false)
      expect(race.line("pub_2027").holdings.to_h { [it.symbol, it.change.round(2)] })
        .to eq("A" => 10.0, "B" => -10.0, "TK" => 50.0, "FL" => -50.0, "EU" => 33.1)
      expect(change("pub_2027")).to eq(6.62)
    end

    it "runs the yardstick and the rules beside it", :aggregate_failures do
      expect(change("sp500")).to eq(5.0)
      expect([change("best_members"), change("worst_members")]).to eq([0.0, 5.0])
      expect([change("best_sector"), change("worst_sector")]).to eq([10.0, -10.0])
      expect(change("sixty_forty")).to eq(3.8)
      expect(change("dogs")).to eq(0.0)
    end

    it "draws each day of the chart from the same closes", :aggregate_failures do
      expect(race.days.size).to eq(7)
      expect(race.line("pub_2027").points.last.round(2)).to eq(6.62)
      expect(race.line("pub_2027").points.first.round(2)).to eq(0.62)
    end

    it "sets every line against the same 1,000 lists of members drawn at random", :aggregate_failures do
      expect(race.draws.changes.size).to eq(1_000)
      expect(race.draws.changes).to eq(race.draws.changes.sort)
      expect(race.draws.changes.minmax).to eq([-10.0, 15.0])
      expect(race.draws.beaten_share(100)).to eq(100.0)
      expect(race.draws.beaten_share(-100)).to eq(0.0)
    end
  end

  it "sets the year's start against the banks' average target, without dividends" do
    travel_to(Time.utc(2027, 1, 13, 12))
    seed(:through => "2027-01-12", :ends => { "TK" => "2027-01-04", "FL" => "2027-01-04" }, "^GSPC" => [4000, 5000, 5000, 5000])
    forecast = WallStreetTargets::Forecast.new(year: 2027, level: 5500, as_of: nil, count: 20, banks_by: nil, sources: [],
                                               outlook: false)
    allow(WallStreetTargets).to receive(:forecasts).and_return([forecast])

    expect(race.forecast.round(6)).to eq(10.0)
  end

  context "with a member's last close of 2026 still to come" do
    before do
      travel_to(Time.utc(2027, 1, 1, 12))
      seed(through: "2026-12-31", ends: { "M2" => "2026-12-30" })
    end

    it "keeps the rules provisional, then settles them once it comes", :aggregate_failures do
      expect(race).to have_attributes(provisional: true, ranked_on: Date.new(2026, 12, 31))

      create(:stock_value, asset: Asset.find_by(symbol: "M2"), date: Date.new(2026, 12, 31), close: 50)
      Asset.find_by(symbol: "M2").refresh_price_cache!
      create(:asset_sync_run, :completed, category: "stock", finished_at: Time.current)
      again = described_class.call(year: 2027, session: session)

      expect(again).to have_attributes(provisional: false)
      expect(again.line("worst_members").holdings.map(&:symbol)).to eq(%w[M2 B])
    end

    it "lets a member that stopped trading weeks before wait no more" do
      Assets::Value.where(asset: Asset.find_by(symbol: "M2"), date: Date.new(2026, 12, 1)..).delete_all
      create(:stock_value, asset: Asset.find_by(symbol: "M2"), date: Date.new(2026, 12, 1), close: 50)
      Asset.find_by(symbol: "M2").refresh_price_cache!

      expect(race.provisional).to be(false)
    end

    it "settles them once 2027 has had a session, whatever is still missing" do
      travel_to(Time.utc(2027, 1, 5, 12))
      seed_dog("A", { "2027-01-04" => 150 })
      seed_dog("B", { "2027-01-04" => 80 })
      seed_dog("EU", { "2027-01-04" => 100 })
      seed_dog("SPY", { "2027-01-04" => 440 }, factory: :etf)

      expect(race).to have_attributes(provisional: false, begun?: true)
    end
  end

  context "with the index changed during 2026 and again in January 2027" do
    # M2 joins in June 2026 and leaves on January 5: the rules rank and draw from the members at the end of 2026.
    before do
      stub_sp500(members: %w[A B C D M1 M2 NP], members_on: Date.new(2026, 12, 31), changes: [
        { date: Date.new(2026, 6, 1), joined: "M2", left: "OLD", why: "size", source: "https://example.com/m2" },
        { date: Date.new(2027, 1, 5), joined: "NEW", left: "M2", why: "size", source: "https://example.com/new" }
      ])
    end

    it "waits for the close of a member at the end of 2026, and ranks it" do
      travel_to(Time.utc(2027, 1, 1, 12))
      seed(through: "2026-12-31", ends: { "M2" => "2026-12-30" })

      expect(race).to have_attributes(provisional: true)
      expect(race.line("worst_members").holdings.map(&:symbol)).to eq(%w[B M2])
    end

    it "draws the random lists from those members" do
      travel_to(Time.utc(2027, 1, 13, 12))
      seed(through: "2027-01-12", ends: { "TK" => "2027-01-04", "FL" => "2027-01-04" })

      expect(race.draws.changes.minmax).to eq([-10.0, 15.0])
    end
  end

  it "works the race out again once the funds' sync has brought their closes" do
    travel_to(Time.utc(2027, 1, 1, 12))
    seed(through: "2026-12-31", ends: { "S1" => "2026-12-30" })
    create(:asset_sync_run, :completed, category: "stock", finished_at: 1.hour.ago)
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    expect(race.provisional).to be(true)

    create(:stock_value, asset: Asset.find_by(symbol: "S1"), date: Date.new(2026, 12, 31), close: 120)
    Asset.find_by(symbol: "S1").refresh_price_cache!
    create(:asset_sync_run, :completed, category: "etf", finished_at: Time.current)

    expect(described_class.call(year: 2027, session: session).provisional).to be(false)
  end

  context "with the year over" do
    before do
      stub_race(year: 2026, symbols: %w[A B], members: %w[A B])
      travel_to(Time.utc(2027, 1, 13, 12))
      seed(through: "2027-01-12")
    end

    it "calls it final only once every fund the rules hold has the year's last close", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 1, 12))
      Assets::Value.where(date: Date.new(2027, 1, 1)..).delete_all
      Assets::Value.where(asset: Asset.find_by(symbol: "S1"), date: Date.new(2026, 12, 31)).delete_all
      Asset.find_each(&:refresh_price_cache!)
      over = described_class.call(year: 2026, session: Assets::GroupSession.new(%w[A B SPY]))

      expect(over).to have_attributes(finished: false, as_of: Date.new(2026, 12, 31))
    end

    it "stops every line at the year's last close", :aggregate_failures do
      over = described_class.call(year: 2026, session: Assets::GroupSession.new(%w[A B SPY]))

      expect(over).to have_attributes(finished: true, as_of: Date.new(2026, 12, 31), provisional: false,
                                      ranked_on: Date.new(2025, 12, 31))
      expect(over.line("pub_2026").holdings.to_h { [it.symbol, it.change.round(2)] }).to eq("A" => 50.0, "B" => -20.0)
      expect(over.line("sp500").change.round(2)).to eq(10.0)
    end
  end

  it "puts a stock without a price after the others" do
    holdings = [described_class::Holding.new("X", 1, nil), described_class::Holding.new("Y", 1, -5.0)]
    line = described_class::Line.new(key: "x", kind: :list, list: nil, holdings: holdings, points: [])

    expect([line.best_first.map(&:symbol), line.change]).to eq([%w[Y X], nil])
  end

  it "reads the spread of the random lists from their changes", :aggregate_failures do
    draws = StockPicksRaces::Draws.new(changes: (1..20).map(&:to_f))

    expect([draws.low, draws.middle, draws.high]).to eq([2.0, 10.5, 19.0])
    expect(draws.beaten_share(5.0)).to eq(20.0)
  end

  context "with a list's stock a close behind the others" do
    let(:session) { Assets::GroupSession.new(%w[A B SPY]) }

    before do
      travel_to(Time.utc(2027, 1, 13, 12))
      seed(through: "2027-01-12", ends: { "EU" => "2027-01-11", "TK" => "2027-01-04", "FL" => "2027-01-04" })
    end

    it "counts it at its last close and names it, without holding the race back", :aggregate_failures do
      line = race.line("pub_2027")

      expect(race.as_of).to eq(Date.new(2027, 1, 12))
      expect(line.late.map { [it.symbol, it.late_on] }).to eq([["FL", Date.new(2027, 1, 4)], ["EU", Date.new(2027, 1, 11)]])
      expect(line.holdings.find { it.symbol == "EU" }.change.round(2)).to eq(33.1)
    end

    it "settles nothing on it" do
      travel_to(Time.utc(2028, 1, 1, 12))

      expect(race.finished).to be(false)
    end
  end

  it "names a list's stock that has no price to start from yet" do
    travel_to(Time.utc(2027, 1, 13, 12))
    seed(through: "2027-01-12", ends: { "TK" => "2027-01-04", "FL" => "2027-01-04" })
    Assets::Value.where(asset: Asset.find_by(symbol: "FL")).delete_all

    expect(race.line("pub_2027")).to have_attributes(change: nil, waiting: [have_attributes(symbol: "FL")])
  end

  context "with only the prices moved" do
    it "keeps the same draw", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 13, 12))
      seed(through: "2027-01-12", ends: { "TK" => "2027-01-04", "FL" => "2027-01-04" })
      before = described_class.new(year: 2027, session: session)
      lists = StockPicksRaces::Draws.lists(2027, before.send(:member_changes).keys)
      changes = before.send(:draws).changes

      Assets::Value.where(asset: Asset.find_by(symbol: "A"), date: Date.new(2027, 1, 12)).update_all(close: 181.5)
      again = described_class.new(year: 2027, session: session)

      expect(StockPicksRaces::Draws.lists(2027, again.send(:member_changes).keys)).to eq(lists)
      expect(again.send(:draws).changes.sum - changes.sum).to be_within(1e-6).of(lists.count { it.include?("A") } * 5.5)
    end
  end
end
