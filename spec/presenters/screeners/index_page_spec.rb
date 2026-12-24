# frozen_string_literal: true

require "rails_helper"

RSpec.describe Screeners::IndexPage do
  let(:pro_ability) { Ability.new(create(:user, :pro)) }

  def build_page(ability: pro_ability, user: nil, **params)
    described_class.build(params: ActionController::Parameters.new(params), ability: ability, user: user)
  end

  describe "#submitted?" do
    it "is true once an indicator_kind is chosen" do
      expect(build_page(indicator_kind: "rsi").submitted?).to be true
      expect(build_page.submitted?).to be false
    end
  end

  describe "#accessible?" do
    it "mirrors the ability's use_screener permission" do
      expect(build_page(ability: pro_ability).accessible?).to be true

      denied = instance_double(Ability)
      allow(denied).to receive(:can?).with(:use_screener, :asset).and_return(false)
      expect(build_page(ability: denied).accessible?).to be false
    end
  end

  describe "#saved_screener" do
    it "resolves the id for its owner and stays nil for anyone else" do
      owner = create(:user, :pro)
      saved = create(:saved_screener, user: owner)
      params = ActionController::Parameters.new(saved_screener_id: saved.id)

      mine = described_class.build(params: params, ability: Ability.new(owner), user: owner)
      expect(mine.saved_screener).to eq(saved)

      someone_else = described_class.build(params: params, ability: pro_ability, user: create(:user))
      expect(someone_else.saved_screener).to be_nil

      guest = described_class.build(params: params, ability: pro_ability)
      expect(guest.saved_screener).to be_nil
    end
  end

  describe "#selected_category" do
    it "defaults to all and rejects unknown categories" do
      expect(build_page.selected_category).to eq("all")
      expect(build_page(category: "stock").selected_category).to eq("stock")
      expect(build_page(category: "watchlist").selected_category).to eq("watchlist")
      expect(build_page(category: "bogus").selected_category).to eq("all")
    end
  end

  describe "#sort" do
    it "defaults to symbol and rejects unknown sorts" do
      expect(build_page.sort).to eq("symbol")
      expect(build_page(sort: "value").sort).to eq("value")
      expect(build_page(sort: "bogus").sort).to eq("symbol")
    end
  end

  describe "#criteria" do
    it "builds a ScreenerCriteria from the params" do
      criteria = build_page(indicator_kind: "rsi", period: "14", output: "value",
                            comparator: "crosses_above", threshold: "70").criteria

      expect(criteria).to be_a(ScreenerCriteria)
      expect(criteria).to be_valid
    end
  end

  describe "#matches" do
    it "returns [] for an unsubmitted form" do
      expect(build_page.matches).to eq([])
    end

    it "returns [] for an ability that denies screener access" do
      denied = instance_double(Ability)
      allow(denied).to receive(:can?).with(:use_screener, :asset).and_return(false)
      page = build_page(ability: denied, indicator_kind: "rsi", output: "value",
                        comparator: "crosses_above", threshold: "70")
      expect(page.matches).to eq([])
    end

    it "sorts the scan results by the requested key" do
      apple = create(:stock, symbol: "AAA", name: "Apple", current_price: 50)
      zeta = create(:stock, symbol: "ZZZ", name: "Zeta", current_price: 10)
      allow(Indicators::ScreenerScanService).to receive(:call).and_return(
        Indicators::ScreenerScanService::Result.new(matches: [{ asset: apple, value: 2 }, { asset: zeta, value: 1 }])
      )

      page = build_page(indicator_kind: "rsi", period: "14", output: "value",
                        comparator: "crosses_above", threshold: "70", sort: "current_price")

      expect(page.matches.pluck(:asset)).to eq([zeta, apple])
    end

    it "sorts by the name shown, custom or translated, whatever its case or accents" do
      names = { "GC=F" => "Gold", "HG=F" => "Copper", "CL=F" => "Crude Oil (WTI)", "GF=F" => "Feeder Cattle",
                "PL=F" => "Platinum" }
      assets = names.map { |symbol, name| create(:commodity, symbol: symbol, name: name) }
      assets << create(:stock, symbol: "EBAY", name: "eBay Inc.")
      assets << create(:stock, symbol: "ALPH", name: "Alpha Corp", custom_name: "Zeta Holdings")
      allow(Indicators::ScreenerScanService).to receive(:call)
        .and_return(Indicators::ScreenerScanService::Result.new(matches: assets.map { |asset| { asset: asset, value: 1 } }))
      sorted = lambda do
        build_page(indicator_kind: "rsi", period: "14", output: "value", comparator: "is_above", threshold: "1",
                   sort: "name").matches.map { |match| match[:asset].processed_name }
      end

      expect(sorted.call)
        .to eq(["Copper", "Crude Oil (WTI)", "eBay Inc.", "Feeder Cattle", "Gold", "Platinum", "Zeta Holdings"])
      expect(I18n.with_locale(:fr, &sorted))
        .to eq(["Bovins d'engraissement", "Cuivre", "eBay Inc.", "Or", "Pétrole brut WTI", "Platine",
                "Zeta Holdings"])
    end
  end

  describe "#matches in a watchlist" do
    let(:criteria) { { indicator_kind: "rsi", period: "14", output: "value", comparator: "is_above", threshold: "1" } }
    let(:apple) { rising_stock("AAPL") }
    let(:coke) { rising_stock("KO") }
    let(:owner) { create(:user) }
    let(:someone_else) { create(:user) }

    # The test store keeps nothing, which would hide a list served to the wrong user.
    before { allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new) }

    def rising_stock(symbol)
      create(:stock, symbol: symbol).tap do |stock|
        seed_asset_values(stock, Array.new(20) { |i| (20 - i).days.ago.to_date }) { |_date, i| { close: 100.0 + i } }
      end
    end

    def symbols(user, category: "watchlist")
      build_page(user: user, category: category, **criteria).matches.map { |match| match[:asset].symbol }
    end

    it "never serves one user's list to another", :aggregate_failures do
      create(:watchlist_item, user: owner, asset: apple)
      create(:watchlist_item, user: someone_else, asset: coke)

      expect(symbols(owner)).to eq(["AAPL"])
      expect(symbols(someone_else)).to eq(["KO"])
      expect(symbols(owner, category: "stock")).to eq(%w[AAPL KO])
    end

    it "follows the list as it changes, without waiting for the cache", :aggregate_failures do
      item = create(:watchlist_item, user: owner, asset: apple)
      expect(symbols(owner)).to eq(["AAPL"])

      create(:watchlist_item, user: owner, asset: coke)
      expect(symbols(owner)).to eq(%w[AAPL KO])

      item.destroy!
      expect(symbols(owner)).to eq(["KO"])
    end
  end

  describe "#scan_fingerprint" do
    it "is stable for identical criteria and differs for changed criteria" do
      base = { indicator_kind: "rsi", output: "value", comparator: "crosses_above", threshold: "70" }

      first_scan = build_page(**base).scan_fingerprint
      second_scan = build_page(**base).scan_fingerprint

      expect(first_scan).to eq(second_scan)
      expect(build_page(**base).scan_fingerprint).not_to eq(build_page(**base, threshold: "30").scan_fingerprint)
    end
  end
end
