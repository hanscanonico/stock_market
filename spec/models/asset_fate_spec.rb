# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetFate do
  describe ".from_config" do
    it "reads a symbol file's fate entry" do
      expect(described_class.from_config("kind" => "bankrupt", "year" => 2024))
        .to eq(described_class.new(kind: "bankrupt", year: 2024))
    end

    it "returns nil for a symbol with no fate" do
      expect(described_class.from_config(nil)).to be_nil
    end
  end

  it "refuses an unknown kind" do
    expect { described_class.new(kind: "vanished", year: 2024) }.to raise_error(ArgumentError, /unknown fate kind/)
  end

  it "refuses a year that is not an Integer" do
    expect { described_class.new(kind: "bankrupt", year: "2024") }.to raise_error(ArgumentError, /Integer/)
  end

  describe "the symbol files" do
    it "give every fate a known kind and an Integer year" do
      expect(Asset.symbols_with_fate).to include("FNMA", "FTT-USD")
    end

    it "has an English and a French notice for every kind" do
      missing = described_class::KINDS.product(%i[en fr]).reject do |kind, locale|
        I18n.exists?("assets.show.fate.#{kind}", locale)
      end

      expect(missing).to be_empty
    end
  end
end
