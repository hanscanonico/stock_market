# frozen_string_literal: true

require "rails_helper"

RSpec.describe Sp500Joins::AlikeService do
  subject(:alike) { described_class.call(additions, span_binds) }

  let(:before_day) { Date.new(2024, 1, 3) }
  let(:start) { Date.new(2025, 1, 3) }
  let(:last_day) { Date.new(2026, 1, 2) }
  # Each member's rise over the year before the start, and its growth over the year after.
  let(:members) { { "LOW" => [1.0, 1.0], "MID" => [1.5, 1.1], "HIGH" => [2.0, 1.2] } }
  let(:span_binds) do
    ids = Asset.where(symbol: members.keys).pluck(:id)
    { span_assets: ids, joined: ids.map { Sp500::KNOWN_FROM }, left: ids.map { "infinity" } }
  end
  let(:additions) do
    [*{ "TOP" => 1.98, "BOTTOM" => 1.0, "ABOVE" => 3.0 }.map { |symbol, run_up| addition(symbol, run_up) },
     addition("LATE", 1.5, on: Date.new(2025, 6, 2))]
  end

  before do
    members.each do |symbol, (run_up, growth)|
      seed_weekdays(symbol, "2024-01-01", "2026-01-05") do |day|
        if day < start then 100
        elsif day < last_day then 100 * run_up
        else 100 * run_up * growth
        end
      end
    end
  end

  def addition(symbol, run_up, on: start)
    move = ->(from, to, stock, index) { Sp500Joins::ResultsService::Move.new(from: from, to: to, stock: stock, index: index) }
    change = Sp500::Change.new(**Sp500::Change.members.index_with(nil), date: on + 3, joined: symbol)
    Sp500Joins::ResultsService::Addition.new(change: change, start: on, missing: nil, news: nil, so_far: nil, chart: {},
                                             before: move.call(on << 12, on, run_up, 1.02),
                                             after: { 12 => move.call(on, on == start ? last_day : on >> 12, 1.0, 1.1) })
  end

  it "sets each new member beside the members whose rise stood within 10 places in 100 of its own", :aggregate_failures do
    expect(alike[["TOP", start]]).to have_attributes(count: 1, ahead: 1.0, rose: 1.0, middle: be_within(1e-9).of(1.2))
    expect(alike[["BOTTOM", start]]).to have_attributes(count: 1, ahead: 0.0, rose: 0.0, middle: be_within(1e-9).of(1.0))
  end

  it "leaves out a new member with no member near its rise, or none priced over its year after", :aggregate_failures do
    expect(alike).not_to have_key(["ABOVE", start])
    expect(alike).not_to have_key(["LATE", Date.new(2025, 6, 2)])
  end

  context "with a band as wide as the step between two members" do
    before { stub_const("#{described_class}::BAND", 1.0 / 3) }

    it "takes in the members next to it, one level with the index counting as behind" do
      expect(alike[["TOP", start]]).to have_attributes(count: 2, ahead: 0.5, rose: 1.0, middle: be_within(1e-9).of(1.15))
    end
  end
end
