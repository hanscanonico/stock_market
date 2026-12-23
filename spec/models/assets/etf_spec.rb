# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::Etf do
  it_behaves_like "an asset subclass", :etf, "etf"

  describe "names" do
    let(:names) { SymbolsNames::EtfNames::NAMES }

    it "gives every fund its own name" do
      expect(names.values.pluck(:name).tally.select { |_name, count| count > 1 }).to be_empty
    end

    it "finds a renamed fund by its former name or ticker", :aggregate_failures do
      former = { "VUG" => "vanguard growth", "VTI" => "vanguard total stock market", "SPYM" => "SPLG" }
      former.each_key { |symbol| create(:etf, symbol: symbol, name: names[symbol][:name]) }

      former.each { |symbol, query| expect(Asset.search(query).map(&:symbol)).to eq([symbol]), query }
    end
  end
end
