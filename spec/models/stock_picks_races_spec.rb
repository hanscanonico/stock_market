# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockPicksRaces do
  let(:lists) { described_class::LISTS.values }

  it "has a race for each year from the first, each with its lists", :aggregate_failures do
    expect(described_class.years).to eq((described_class.years.min..described_class.years.max).to_a)
    expect(described_class::RACES.values).to all(be_present)
  end

  it "keeps showing the last race once its year is over, until the next one has lists" do
    last = described_class.years.max

    expect(described_class.current_year(Date.new(last + 1, 6, 1))).to eq(last)
  end

  it "says where a list was read, and which share class it left open", :aggregate_failures do
    lists.each do |list|
      expect(list.read_at).to be_present, list.key if list.paywalled
      expect(list.assumed + list.of_two - list.symbols).to be_empty, list.key
    end
    expect(described_class::LISTS.fetch("motley_fool_2027").reprinted_on).to eq("Longbridge")
  end

  it "takes each list from an article published before its year began", :aggregate_failures do
    lists.each do |list|
      expect(list.published_on).to be < Date.new(list.year, 1, 1), list.key
      expect([list.url, *list.read_at]).to all(start_with("https://")), list.key
      expect(list.weights.values).to all(be_positive), list.key
      expect(list.publisher).to be_present, list.key
    end
  end

  it "puts each list in the race of its own year" do
    described_class::RACES.each { |year, raced| expect(raced.map(&:year)).to all(eq(year)) }
  end

  it "prices every stock of every list, and every member of the S&P 500", :aggregate_failures do
    defined = Asset.all_defined_symbols.pluck(:symbol)

    expect(defined).to include(*lists.flat_map(&:symbols))
    expect(defined).to include(*described_class.members_at_end_of(2026))
  end

  it "keeps the stocks added for the lists out of the agents' own picks" do
    expect(Asset.symbols_traded_by_name_only).to include("AA", "AB", "CICHY", "CRBG", "FPS", "HLI", "UHAL")
  end

  it "rebuilds the S&P 500 of a year's end from the changes since", :aggregate_failures do
    expect(described_class.members_at_end_of(2026).size).to eq(503)
    expect(described_class.members_at_end_of(2025)).to include("ARE", "MOS", "KVUE")
    expect(described_class.members_at_end_of(2025)).not_to include("LNG", "ROIV", "HONA")
    expect(described_class.members_at_end_of(2025).size).to eq(503)
  end

  it "names each change by the symbol its company has now", :aggregate_failures do
    members = described_class::SP500.fetch("members")
    changes = described_class::SP500.fetch("changes")

    expect(changes.filter_map { it["joined"] }).to all(be_in(members))
    expect(changes.filter_map { it["left"] } & members).to be_empty
  end

  it "holds lists chosen by an AI, with the AI named" do
    expect(lists.select(&:chosen_by).map { [it.key, it.chosen_by] })
      .to include(["chatgpt_finbold_2027", "ChatGPT"], ["chatgpt_finbold_2026", "ChatGPT"])
  end

  it "keeps the shares of a list given as amounts" do
    expect(described_class::LISTS.fetch("chatgpt_finbold_2026").weights.values_at("MSFT", "LLY")).to eq([25, 10])
  end
end
