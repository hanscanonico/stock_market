# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetTakeover do
  let(:takeover) { described_class.new(symbol: "GONE", closed_on: Date.new(2026, 12, 2), cash_per_share: 73.to_d) }

  before { stub_const("AssetTakeover::REGISTRY", { "GONE" => takeover }) }

  describe ".closed" do
    it "finds a takeover that closed on the day" do
      expect(described_class.closed("GONE", on: Date.new(2026, 12, 2))).to eq(takeover)
    end

    it "ignores a takeover that has not closed yet" do
      expect(described_class.closed("GONE", on: Date.new(2026, 12, 1))).to be_nil
    end

    it "ignores a symbol nobody bought" do
      expect(described_class.closed("KEPT", on: Date.new(2026, 12, 2))).to be_nil
    end
  end

  describe ".symbols_closed_by" do
    it "lists the symbols whose takeover had closed by the day" do
      expect([Date.new(2026, 12, 1), Date.new(2026, 12, 3)].map { |on| described_class.symbols_closed_by(on) })
        .to eq([[], ["GONE"]])
    end
  end

  it "refuses a payout that is not positive" do
    expect { described_class.new(symbol: "GONE", closed_on: Date.current, cash_per_share: 0.to_d) }
      .to raise_error(ArgumentError, /positive/)
  end

  describe "the takeovers file" do
    let(:registry) { described_class.load(Rails.root.join("config/symbols/takeovers.yml")) }

    it "records Bio-Techne's cash takeover by Merck KGaA" do
      expect(registry.fetch("TECH")).to have_attributes(closed_on: Date.new(2026, 12, 2), cash_per_share: 73)
    end

    it "reads a date and an amount written without quotes" do
      path = Rails.root.join("tmp/takeovers_spec_#{Process.pid}.yml")
      File.write(path, "GONE:\n  closed_on: 2027-01-10\n  cash_per_share: 41.50\n")

      expect(described_class.load(path).fetch("GONE"))
        .to have_attributes(closed_on: Date.new(2027, 1, 10), cash_per_share: BigDecimal("41.5"))
    ensure
      File.delete(path)
    end

    it "lists no symbol that still syncs, since its quotes have stopped" do
      expect(registry.keys & Asset.all_symbols_by_category.values.flatten).to be_empty
    end
  end
end
