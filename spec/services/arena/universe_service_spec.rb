# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::UniverseService do
  let(:agent) { create(:arena_agent) }
  let(:today) { Date.current }

  it "includes an asset with a fresh price" do
    fresh = create(:stock, symbol: "FRESH")
    create(:stock_value, asset: fresh, date: today - 1)
    create(:stock_value, asset: fresh, date: today)

    expect(described_class.call(agent: agent, as_of: today)).to include(fresh)
  end

  it "excludes an asset whose price is older than Quotes::MAX_STALENESS_DAYS" do
    stale = create(:stock, symbol: "STALE")
    create(:stock_value, asset: stale, date: today - 20)
    create(:stock_value, asset: stale, date: today - 10)

    expect(described_class.call(agent: agent, as_of: today)).not_to include(stale)
  end

  it "excludes an asset with only a single price row" do
    single = create(:stock, symbol: "SINGLE")
    create(:stock_value, asset: single, date: today)

    expect(described_class.call(agent: agent, as_of: today)).not_to include(single)
  end

  it "excludes a company that is gone, even while its shares still trade" do
    gone = create(:stock, symbol: "BIGGQ")
    create(:stock_value, asset: gone, date: today - 1)
    create(:stock_value, asset: gone, date: today)

    expect(described_class.call(agent: agent, as_of: today)).not_to include(gone)
  end

  describe ".shares_priced_on?" do
    let(:day) { Date.new(2026, 11, 26) }

    before { [day - 1, day + 1].each { |date| create(:stock_value, asset: create(:stock), date: date) } }

    def two_bars(asset) = [day - 1, day].each { |date| create(:stock_value, asset: asset, date: date) }

    it "is false on a day with bars for coins and none for shares" do
      two_bars(create(:crypto))

      expect(described_class.shares_priced_on?(day)).to be(false)
    end

    it "is true on a day one exchange trades, even once later bars are in" do
      paris = create(:stock, symbol: "AC.PA")
      two_bars(paris)
      create(:stock_value, asset: paris, date: day + 1)

      expect(described_class.shares_priced_on?(day)).to be(true)
    end
  end

  describe ".market_quotes?" do
    let(:taiwan) { create(:index, symbol: "^TWII", currency: "TWD") }

    def quote(factory, **attributes)
      asset = create(factory, **attributes)
      [today - 1, today].each { |date| create(:stock_value, asset: asset, date: date) }
    end

    it "is true while others of its kind and currency have recent prices" do
      quote(:index, symbol: "^TWOII", currency: "TWD")

      expect(described_class.market_quotes?(taiwan, as_of: today)).to be(true)
    end

    it "is false during a holiday of its own market, whatever trades elsewhere" do
      quote(:index, symbol: "^GSPC", currency: "USD")
      quote(:stock, symbol: "TSMC", currency: "TWD")

      expect(described_class.market_quotes?(taiwan, as_of: today)).to be(false)
    end
  end

  context "with a fund that trades only by name" do
    let(:cash_fund) { create(:etf, symbol: "CASHY") }

    before do
      flagged = { name: "Cash Fund", currency: "USD", arena: "by_name" }
      stub_const("SymbolsNames::EtfNames::NAMES", SymbolsNames::EtfNames::NAMES.merge("CASHY" => flagged))
      [today - 1, today].each { |date| create(:stock_value, asset: cash_fund, date: date) }
    end

    it "leaves it out of what a strategy picks from, in the whole market or its category", :aggregate_failures do
      etfs = Arena::Agent.new(strategy_key: "custom_rules", config: { "category" => "etf" })

      expect(described_class.call(agent: agent, as_of: today)).not_to include(cash_fund)
      expect(described_class.call(agent: etfs, as_of: today)).not_to include(cash_fund)
      expect(described_class.call(as_of: today)).not_to include(cash_fund)
    end

    it "opens it to an agent whose owner's assistant names what it picks" do
      expect(described_class.call(agent: Arena::Agent.new(strategy_key: "assistant_picks"), as_of: today)).to include(cash_fund)
    end

    it "opens it to an agent that names it" do
      named = Arena::Agent.new(strategy_key: "custom_rules", config: { "symbols" => ["CASHY"] })

      expect(described_class.call(agent: named, as_of: today)).to eq([cash_fund])
    end
  end

  context "with a company bought out for cash" do
    let(:bought) { create(:stock, symbol: "GONE") }

    before do
      stub_const("AssetTakeover::REGISTRY",
                 { "GONE" => AssetTakeover.new(symbol: "GONE", closed_on: today - 1, cash_per_share: 10.to_d) })
      [today - 3, today - 2].each { |date| create(:stock_value, asset: bought, date: date) }
    end

    it "excludes it from the closing day, while its last close is still fresh" do
      expect(described_class.call(agent: agent, as_of: today - 1)).not_to include(bought)
    end

    it "includes it the day before the closing" do
      expect(described_class.call(agent: agent, as_of: today - 2)).to include(bought)
    end
  end

  it "keeps to the assets a rulebook names" do
    chosen, other = create_list(:stock, 2)
    [chosen, other].product([today - 1, today]) { |asset, date| create(:stock_value, asset: asset, date: date) }
    agent = build(:arena_agent, strategy_key: "custom_rules", config: { "symbols" => [chosen.symbol] })

    expect(described_class.call(agent: agent, as_of: today)).to eq([chosen])
  end

  it "excludes a fresh FX pair" do
    pair = create(:foreign_exchange, symbol: "EURJPY=X", quote_currency: "JPY")
    create(:stock_value, asset: pair, date: today - 1)
    create(:stock_value, asset: pair, date: today)

    expect(described_class.call(agent: agent, as_of: today)).not_to include(pair)
  end

  context "with a past as_of" do
    let(:as_of) { today - 400 }

    it "includes an asset that had fresh bars on that date, though it trades on today" do
      listed = create(:stock, symbol: "LISTED")
      [as_of - 1, as_of, today].each { |date| create(:stock_value, asset: listed, date: date) }

      expect(described_class.call(agent: agent, as_of: as_of)).to include(listed)
    end

    it "excludes an asset whose first bars come after that date" do
      later = create(:stock, symbol: "LATER")
      [as_of + 1, as_of + 2, today].each { |date| create(:stock_value, asset: later, date: date) }

      expect(described_class.call(agent: agent, as_of: as_of)).not_to include(later)
    end

    it "excludes an asset with a single bar on or before that date" do
      newcomer = create(:stock, symbol: "NEWCOMER")
      [as_of, as_of + 1, today].each { |date| create(:stock_value, asset: newcomer, date: date) }

      expect(described_class.call(agent: agent, as_of: as_of)).not_to include(newcomer)
    end

    it "excludes an asset whose bars had gone stale by that date" do
      paused = create(:stock, symbol: "PAUSED")
      [as_of - 20, as_of - 10, today].each { |date| create(:stock_value, asset: paused, date: date) }

      expect(described_class.call(agent: agent, as_of: as_of)).not_to include(paused)
    end
  end

  context "with a strategy whose registry entry narrows the universe" do
    it "still applies the freshness filter within the narrowed category" do
      narrowed_agent = create(:arena_agent, strategy_key: "goldbug")
      fresh_commodity = create(:asset, symbol: "GOLD", assetable: build(:assets_commodity))
      create(:stock_value, asset: fresh_commodity, date: today - 1)
      create(:stock_value, asset: fresh_commodity, date: today)
      stale_commodity = create(:asset, symbol: "SILVER", assetable: build(:assets_commodity))
      create(:stock_value, asset: stale_commodity, date: today - 20)
      create(:stock_value, asset: stale_commodity, date: today - 10)
      fresh_stock = create(:stock, symbol: "NOTCOMMODITY")
      create(:stock_value, asset: fresh_stock, date: today - 1)
      create(:stock_value, asset: fresh_stock, date: today)

      universe = described_class.call(agent: narrowed_agent, as_of: today)

      expect(universe).to include(fresh_commodity)
      expect(universe).not_to include(stale_commodity)
      expect(universe).not_to include(fresh_stock)
    end
  end
end
