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
      former = { "VUG" => "vanguard growth", "VTI" => "vanguard total stock market", "SPYM" => "SPLG",
                 "SPY" => "SPDR S&P 500 ETF Trust", "XLK" => "technology select sector spdr fund" }
      former.each_key { |symbol| create(:etf, symbol: symbol, name: names[symbol][:name]) }

      former.each { |symbol, query| expect(Asset.search(query).map(&:symbol)).to eq([symbol]), query }
    end

    it "keeps the former name of every fund renamed by its issuer" do
      renamed = names.select { |_symbol, fund| fund[:name].match?(/Vanguard Morningstar|Select Sector/) }

      expect(renamed.values).to all(include(:aka))
    end

    # Agents rank every asset they aren't told to avoid: see docs/adr/0022-funds-traded-by-name.md.
    it "keeps cash, short-term bond and leveraged funds out of the agents' own picks" do
      expect(Asset.symbols_traded_by_name_only).to include("SGOV", "BIL", "JPST", "JAAA", "VGSH", "BSV", "VCSH", "TQQQ")
    end
  end
end
