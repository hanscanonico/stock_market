# frozen_string_literal: true

require "rails_helper"

RSpec.describe DogsOfTheDowLists do
  let(:lists) { described_class::LISTS.values }

  it "has the list of the year under way, and of the next one from December 15" do
    today = Time.zone.today
    coming = (today.year + 1 if today >= Date.new(today.year, 12, 15))

    expect(described_class::LISTS.keys).to include(*[today.year, coming].compact)
  end

  it "has thirty members at the start of each year, and every change its source", :aggregate_failures do
    expect(lists.map { it.thirty.size }.uniq).to eq([30])
    expect(described_class::CONFIG.dig("members", "changes")).to all(include("source" => start_with("https://")))
  end

  it "follows each published list from the year's members, highest yield first", :aggregate_failures do
    lists.select(&:published?).each do |list|
      expect(list.yields.size).to eq(described_class::SIZE), list.year.to_s
      expect(list.thirty).to include(*list.yields.keys), list.year.to_s
      expect(list.yields.values).to eq(list.yields.values.sort.reverse), list.year.to_s
      expect(described_class::CONFIG.dig("lists", list.year, "source")).to start_with("https://")
    end
  end

  it "ranks a list not published yet from a sourced dividend of each member", :aggregate_failures do
    lists.reject(&:published?).each do |list|
      expect(list.dividends.keys).to match_array(list.thirty)
      paying = described_class::CONFIG.dig("lists", list.year, "dividends").reject { |_symbol, entry| entry["annual"].zero? }
      expect(paying.values).to all(include("source" => start_with("https://")))
    end
  end

  it "has the prices of each company it follows, stored or written by hand", :aggregate_failures do
    expect(Asset.all_defined_symbols.pluck(:symbol)).to include(*described_class.symbols, "DIA")
    lists.each do |list|
      (list.thirty | list.yields&.keys.to_a).select { described_class::UNLISTED.key?(it) }.each do |symbol|
        expect(described_class::UNLISTED[symbol].change(list.year)).to be_a(Float), "#{symbol} #{list.year}"
      end
    end
  end

  it "counts what a company no longer quoted paid during the year", :aggregate_failures do
    walgreens = described_class::UNLISTED.fetch("WBA")

    expect(walgreens.change(2024)).to be_within(0.01).of((((9.33 + 1.00) / 26.11) - 1) * 100)
    expect(walgreens.change(2018)).to be_nil
  end
end
