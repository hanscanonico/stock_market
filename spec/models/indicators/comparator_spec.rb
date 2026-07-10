# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::Comparator do
  describe ".names" do
    it "lists every registered comparator" do
      expect(described_class.names).to eq(%w[crosses_above crosses_below is_above is_below])
    end
  end

  describe ".fetch" do
    it "returns the comparator by name" do
      expect(described_class.fetch("is_above")).to be_a(described_class)
      expect(described_class.fetch("is_above").name).to eq("is_above")
    end

    it "raises for an unknown comparator" do
      expect { described_class.fetch("bogus") }.to raise_error(KeyError)
    end
  end

  describe "#crossing?" do
    it "is true only for crossing comparators" do
      expect(described_class.fetch("crosses_above")).to be_crossing
      expect(described_class.fetch("is_above")).not_to be_crossing
    end
  end
end
