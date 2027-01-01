# frozen_string_literal: true

require "rails_helper"

RSpec.describe IpoList do
  include ActiveSupport::Testing::TimeHelpers

  let(:entries) { described_class::ENTRIES.values }

  it "gives each stock its first weekday on the market since 2004, oldest first", :aggregate_failures do
    expect(entries.map(&:first_day)).to eq(entries.map(&:first_day).sort)
    expect(entries.map(&:first_day)).to all(be_on_weekday)
    expect(entries.first.first_day).to be >= Date.new(2004, 1, 1)
  end

  it "has an offer price or a direct listing, and a source, for each", :aggregate_failures do
    expect(entries.reject(&:direct?).map(&:offer)).to all(be_positive)
    expect(entries.map(&:source)).to all(start_with("https://"))
  end

  it "names stocks the site follows, or that were bought for cash" do
    known = SymbolsNames::StockNames::NAMES.keys + AssetTakeover::REGISTRY.keys

    expect(described_class::ENTRIES.keys - known).to be_empty
  end

  it "keeps out the listings checked and left out" do
    expect(described_class::ENTRIES.keys & %w[TMUS ARGX SKHY VICI VG BX AFRM BLDR DEI EXR KRG LDOS SB]).to be_empty
  end

  it "says how each company that came back to the market had left it, with a source" do
    returned = YAML.load_file(described_class::FILE, permitted_classes: [Date]).values.select { it["returned"] }

    expect(returned.map { it.values_at("returned", "returned_source") })
      .to all(match([be_in(%w[buyout takeover bankruptcy]), start_with("https://")]))
  end

  it "holds a stock young for five years from its first day", :aggregate_failures do
    entry = described_class::ENTRIES.fetch("SPCX")

    travel_to(entry.first_day + 5.years - 1.day) { expect(entry).to be_young }
    travel_to(entry.first_day + 5.years) { expect(entry).not_to be_young }
  end
end
