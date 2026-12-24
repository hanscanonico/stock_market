# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::Index do
  it_behaves_like "an asset subclass", :index, "index"

  describe ".table_name" do
    it "uses 'indexes' as the table name" do
      expect(described_class.table_name).to eq("indexes")
    end
  end

  describe "names" do
    let(:names) { SymbolsNames::IndexNames::NAMES }

    it "gives every index its own name in both languages", :aggregate_failures do
      %i[name name_fr].each do |key|
        shown = names.values.map { |index| index[key] || index[:name] }
        expect(shown.tally.select { |_name, count| count > 1 }).to be_empty
      end
    end

    it "quotes each index in the currency of its market" do
      expect(names.slice("^FTSE", "^N225", "^STOXX50E", "^GSPTSE").transform_values { |index| index[:currency] })
        .to eq("^FTSE" => "GBP", "^N225" => "JPY", "^STOXX50E" => "EUR", "^GSPTSE" => "CAD")
    end

    it "finds the indexes of London, Tokyo, the euro area and Toronto by what people call them", :aggregate_failures do
      searches = { "^FTSE" => ["ftse", "footsie", "uk 100"], "^N225" => ["nikkei", "japan 225"],
                   "^STOXX50E" => ["euro stoxx", "eurostoxx"], "^GSPTSE" => %w[tsx toronto] }
      searches.each_key { |symbol| create(:index, symbol: symbol, name: names[symbol][:name]) }

      searches.each do |symbol, queries|
        queries.each { |query| expect(Asset.search(query).map(&:symbol)).to eq([symbol]), query }
      end
    end
  end
end
