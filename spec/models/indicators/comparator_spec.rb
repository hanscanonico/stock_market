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

  describe "#met?" do
    def met?(name, from:, to:, threshold: 50.0)
      described_class.fetch(name).met?(prev_left: from, curr_left: to, prev_right: threshold, curr_right: threshold)
    end

    it "counts a crossing as the value leaves the threshold, not as it reaches it", :aggregate_failures do
      expect(met?("crosses_above", from: 49.0, to: 50.0)).to be(false)
      expect(met?("crosses_above", from: 50.0, to: 51.0)).to be(true)
      expect(met?("crosses_below", from: 51.0, to: 50.0)).to be(false)
      expect(met?("crosses_below", from: 50.0, to: 49.0)).to be(true)
    end

    it "takes a value on the threshold as neither above nor below it", :aggregate_failures do
      expect(met?("is_above", from: 51.0, to: 50.0)).to be(false)
      expect(met?("is_below", from: 49.0, to: 50.0)).to be(false)
    end
  end
end
