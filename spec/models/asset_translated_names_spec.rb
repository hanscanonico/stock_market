# frozen_string_literal: true

require "rails_helper"

RSpec.describe Asset do
  let!(:gold) { create(:commodity, symbol: "GC=F", name: "Gold") }
  let!(:abbott) { create(:stock, symbol: "ABT", name: "Abbott Laboratories Corporation") }

  def in_french(&) = I18n.with_locale(:fr, &)

  it "shows the French name on French pages only", :aggregate_failures do
    expect(gold.processed_name).to eq("Gold")
    expect(in_french { gold.processed_name }).to eq("Or")
    expect(in_french { abbott.processed_name }).to eq("Abbott Laboratories Corporation")
  end

  it "prefers the name an admin has set" do
    gold.update!(custom_name: "Gold futures")

    expect(in_french { gold.processed_name }).to eq("Gold futures")
  end

  it "finds an asset by the start of a word of its French name, ahead of the other matches", :aggregate_failures do
    create(:commodity, symbol: "HE=F", name: "Lean Hogs") # "Porc maigre"
    expect(in_french { described_class.search("or").order(:symbol).to_a }).to eq([gold, abbott])
    expect(in_french { described_class.search("gold").to_a }).to eq([gold])
    expect(described_class.search("or").to_a).to eq([abbott])
  end

  it "finds a French name typed without its accents" do
    oil = create(:commodity, symbol: "CL=F", name: "Crude Oil (WTI)")

    expect(in_french { %w[petrole Pétrole].map { |query| described_class.search(query).to_a } }).to eq([[oil], [oil]])
  end

  it "keeps the usual order for a search made only of spaces" do
    expect(in_french { described_class.search("  ").order(:symbol).to_a }).to eq([abbott, gold])
  end

  it "keeps a search inside its category" do
    expect(in_french { described_class.search("or").in_category("stock").to_a }).to eq([abbott])
  end

  it "sorts by the name shown", :aggregate_failures do
    silver = create(:commodity, symbol: "SI=F", name: "Silver")
    copper = create(:commodity, symbol: "HG=F", name: "Copper")

    expect(described_class.by_type("commodity").in_name_order).to eq([copper, gold, silver])
    expect(in_french { described_class.by_type("commodity").in_name_order }).to eq([silver, copper, gold])
  end

  it "has a French name for every commodity, currency pair and interest rate, bar those spelled the same" do
    symbols = described_class.all_symbols_by_category.values_at(:commodity, :foreign_exchange, :interest_rate).flatten

    expect(symbols - in_french { described_class.translated_names.keys }).to eq(["PA=F"])
  end
end
