# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetImporters::BaseImporterService do
  let(:importer) { described_class.new(symbol: "TEST", name: "Test Company") }

  describe "#parse_date" do
    it "parses standard date format" do
      expect(importer.send(:parse_date, "2025-01-15")).to eq(Date.new(2025, 1, 15))
    end

    it "parses datetime format" do
      expect(importer.send(:parse_date, "2025-01-15 10:30:00")).to eq(Date.new(2025, 1, 15))
    end

    it "parses timezone-aware datetime format" do
      expect(importer.send(:parse_date, "2025-01-15 10:30:00-04:00")).to eq(Date.new(2025, 1, 15))
    end

    it "returns nil for invalid date" do
      expect(importer.send(:parse_date, "invalid-date")).to be_nil
    end

    it "returns nil for nil input" do
      expect(importer.send(:parse_date, nil)).to be_nil
    end
  end
end
