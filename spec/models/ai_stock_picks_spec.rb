# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiStockPicks do
  let(:lists) { described_class::LISTS }

  it "keeps every list it found since 2023, oldest first", :aggregate_failures do
    expect(lists.size).to be >= 54
    expect(lists.map(&:key).uniq.size).to eq(lists.size)
    expect(lists.map(&:published_on)).to eq(lists.map(&:published_on).sort)
    expect(lists.first.published_on).to eq(Date.new(2023, 2, 17))
    expect(described_class::CHECKED_ON).to be >= lists.last.published_on
  end

  it "says who published each list, which AI chose it, and in what parts", :aggregate_failures do
    lists.each do |list|
      expect(list.url).to start_with("https://"), list.key
      expect([list.publisher, list.author]).to all(be_present), list.key
      expect(list.chosen_by).to be_present, list.key
      expect(list.note.keys).to match_array(%w[en fr]), list.key if list.note
      expect(list.about.keys).to match_array(%w[en fr]), list.key
      expect(list.weights.values).to all(be_positive), list.key
      expect(list.assumed + list.of_two + list.named_as.keys - list.symbols).to be_empty, list.key
      expect(list.own_start).to be < list.published_on, list.key if list.own_start
    end
  end

  it "reads the lists the stock picks race follows from its file", :aggregate_failures do
    race = StockPicksRaces::LISTS.fetch("chatgpt_finbold_2026")
    list = lists.find { it.key == "chatgpt_finbold_2026" }

    expect(list.to_h.slice(:publisher, :author, :chosen_by, :published_on, :url, :weights))
      .to eq(race.to_h.slice(:publisher, :author, :chosen_by, :published_on, :url, :weights))
    expect(list.about.fetch("en")).to eq("$1,000 for 2026")
    expect(list).to be_weighted
    expect(lists.find { it.key == "chatgpt_finbold_2027" }).not_to be_weighted
  end

  it "names every stock it can't price, and only those", :aggregate_failures do
    stored = SymbolsNames::StockNames::NAMES.keys + SymbolsNames::EtfNames::NAMES.keys + AssetTakeover::REGISTRY.keys

    expect(described_class.symbols - stored).to match_array(described_class::NAMES.keys)
    expect(described_class::NAMES.keys & stored).to be_empty
  end

  it "keeps the closes of stocks not stored here with their sources, and Roku at what Fox paid", :aggregate_failures do
    expect(described_class::CONFIG.fetch("closes").values.flat_map { it.fetch("sources") }).to all(start_with("https://"))
    expect(described_class::CLOSES.keys & SymbolsNames::StockNames::NAMES.keys).to be_empty
    expect(described_class.deal_value("ROKU", on: Date.new(2026, 11, 6))).to eq(BigDecimal("160.600536"))
    expect(described_class.deal_value("ROKU", on: Date.new(2026, 11, 5))).to be_nil
    expect(described_class.source("ROKU")).to start_with("https://www.sec.gov/")
    expect(described_class.source("WBA")).to start_with("https://www.financialcontent.com/")
  end

  it "counts two share classes of a company as one" do
    expect(%w[GOOG GOOGL AAPL].map { described_class.company(it) }).to eq(%w[GOOGL GOOGL AAPL])
  end
end
