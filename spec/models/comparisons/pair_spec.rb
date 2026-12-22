# frozen_string_literal: true

require "rails_helper"

RSpec.describe Comparisons::Pair do
  describe ".parse" do
    it "splits on -vs- whatever the case, keeping dots and dashes", :aggregate_failures do
      expect(described_class.parse("brk-b-vs-cspx.l")).to eq(%w[BRK-B CSPX.L])
      expect(described_class.parse("NVDA-VS-amd")).to eq(%w[NVDA AMD])
    end

    it "moves a retired symbol to its successor" do
      expect(described_class.parse("bk-vs-jpm")).to eq(%w[BNY JPM])
    end

    it "refuses anything but two symbols", :aggregate_failures do
      expect(described_class.parse("nvda")).to be_nil
      expect(described_class.parse("a-vs-b-vs-c")).to be_nil
      expect(described_class.parse("nvda-vs-")).to be_nil
    end
  end

  describe ".for" do
    it "keeps a popular pair's order, in either order given", :aggregate_failures do
      expect(described_class.for("AMD", "NVDA").slug).to eq("nvda-vs-amd")
      expect(described_class.for("NVDA", "AMD")).to be_popular
    end

    it "sorts any other pair alphabetically" do
      expect(described_class.for("MSFT", "AMD")).to have_attributes(slug: "amd-vs-msft", popular?: false)
    end
  end

  it "lists distinct popular pairs of two different symbols", :aggregate_failures do
    expect(described_class::POPULAR.size).to eq(18)
    expect(described_class::POPULAR.map { |pair| pair.symbols.sort }.uniq.size).to eq(18)
    expect(described_class::POPULAR).to all(satisfy { |pair| pair.first != pair.second })
  end
end
