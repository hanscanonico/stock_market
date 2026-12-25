# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockGroup do
  it "lists at least five stocks a group, each once, that we import and that trade in dollars", :aggregate_failures do
    tracked = Asset.all_defined_symbols.select { |symbol| symbol[:category].to_s == "stock" }.pluck(:symbol)

    described_class::ALL.each_value do |group|
      expect(group.symbols.size).to be >= 5, group.slug
      expect(group.symbols).to eq(group.symbols.uniq), group.slug
      expect(group.symbols - tracked).to be_empty, group.slug
      expect(group.symbols.map { |symbol| Asset.currency_for_symbol(symbol)[:currency] }.uniq).to eq(["USD"]), group.slug
    end
  end

  it "names and describes each group in both languages", :aggregate_failures do
    %i[en fr].each do |locale|
      I18n.with_locale(locale) do
        texts = described_class.all.flat_map { |group| [group.name, group.members] }
        expect(texts.uniq.size).to eq(described_class.all.size * 2)
        expect(texts.grep(/translation missing/i)).to be_empty
      end
    end
  end

  it "holds no more stocks than a list of live prices follows" do
    expect(described_class.all.map { |group| group.symbols.size }.max).to be < LiveQuotes::PriceList::MOST
  end

  it "doesn't know other names" do
    expect { described_class.find("tulips") }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
