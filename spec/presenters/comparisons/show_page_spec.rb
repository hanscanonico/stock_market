# frozen_string_literal: true

require "rails_helper"

RSpec.describe Comparisons::ShowPage do
  include ActiveSupport::Testing::TimeHelpers

  let(:nvda) { create(:stock, symbol: "NVDA") }
  let(:amd) { create(:stock, symbol: "AMD") }

  before { travel_to(Date.new(2026, 12, 22)) }

  def page(*symbols) = described_class.build(symbols: symbols)
  def note_keys(*symbols) = page(*symbols).notes.map(&:first)

  describe ".build" do
    before do
      seed_closes(nvda, from: Date.new(2016, 1, 4), to: Date.new(2026, 12, 21))
      seed_closes(amd, from: Date.new(2016, 1, 4), to: Date.new(2026, 12, 21))
    end

    it "orders the assets as the pair's address does" do
      expect(page("AMD", "NVDA").assets).to eq([nvda, amd])
    end

    it "draws changes in percent, with their sign" do
      expect(page("NVDA", "AMD").chart_options.dig(:scales, :y, :ticks, :format)).to eq(style: "unit", unit: "percent", signDisplay: "exceptZero")
    end

    it "refuses the same symbol twice, an unknown one, and anything but a US stock or ETF", :aggregate_failures do
      [create(:stock, symbol: "AIR.PA", currency: "EUR"), create(:stock, symbol: "EURO", currency: "EUR"), create(:etf, symbol: "CSPX.L", currency: "USD"),
       create(:crypto, symbol: "BTC-USD"), create(:index, symbol: "^GSPC")]
        .each { |asset| seed_closes(asset, from: Date.new(2021, 1, 4), to: Date.new(2026, 12, 21)) }

      [%w[NVDA NVDA], %w[NVDA ZZZZ], %w[NVDA AIR.PA], %w[NVDA EURO], %w[NVDA CSPX.L], %w[NVDA BTC-USD], %w[NVDA ^GSPC], nil].each do |symbols|
        expect { described_class.build(symbols: symbols) }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end

  context "with two stocks that share every session" do
    before do
      seed_closes(nvda, from: Date.new(2016, 1, 4), to: Date.new(2026, 12, 21))
      seed_closes(amd, from: Date.new(2016, 1, 4), to: Date.new(2026, 12, 21))
    end

    it "explains nothing" do
      expect(note_keys("NVDA", "AMD")).to be_empty
    end
  end

  context "with an ETF a session behind" do
    before do
      seed_closes(nvda, from: Date.new(2016, 1, 4), to: Date.new(2026, 12, 21))
      seed_closes(create(:etf, symbol: "SPY"), from: Date.new(2016, 1, 4), to: Date.new(2026, 12, 18))
    end

    it "says where both columns end" do
      expect(page("NVDA", "SPY").notes).to eq([[:ends, { date: "Dec 18, 2026" }]])
    end
  end

  context "with a younger stock" do
    before do
      seed_closes(nvda, from: Date.new(2016, 1, 4), to: Date.new(2026, 12, 21))
      seed_closes(amd, from: Date.new(2026, 2, 2), to: Date.new(2026, 12, 21))
    end

    it "says where its prices start and why the 52-week distance is blank" do
      expect(page("NVDA", "AMD").notes).to eq(
        [[:starts, { symbol: "AMD", date: "Feb 2, 2026" }],
         [:year_range_short, { symbol: "AMD", date: "Dec 21, 2026" }]]
      )
    end
  end

  context "with a stock that stopped trading" do
    before do
      seed_closes(nvda, from: Date.new(2016, 1, 4), to: Date.new(2026, 12, 21))
      seed_closes(amd, from: Date.new(2016, 1, 4), to: Date.new(2026, 3, 23))
    end

    it "says where both columns end and that periods count back from there" do
      expect(note_keys("NVDA", "AMD")).to eq(%i[ends stale])
    end
  end

  context "with a hole in one stock's prices" do
    before do
      [nvda, amd].each do |asset|
        seed_closes(asset, from: Date.new(2016, 1, 4), to: Date.new(2026, 11, 16))
        seed_closes(asset, from: Date.new(2026, 12, 16), to: Date.new(2026, 12, 21))
      end
      seed_closes(nvda, from: Date.new(2026, 11, 17), to: Date.new(2026, 12, 15))
    end

    it "names the days without a shared session" do
      expect(page("NVDA", "AMD").notes).to eq([[:break, { from: "Nov 16, 2026", to: "Dec 16, 2026" }]])
    end
  end

  context "with a shared session over a week old" do
    before do
      seed_closes(nvda, from: Date.new(2016, 1, 4), to: Date.new(2026, 12, 14))
      seed_closes(amd, from: Date.new(2016, 1, 4), to: Date.new(2026, 12, 14))
    end

    it "says why the week is blank" do
      expect(note_keys("NVDA", "AMD")).to eq(%i[after_end])
    end
  end

  context "with a shared session exactly a week old" do
    before { [nvda, amd].each { |asset| seed_closes(asset, from: Date.new(2016, 1, 4), to: Date.new(2026, 12, 15)) } }

    it "says that the week beginning that day is blank" do
      expect(page("NVDA", "AMD").notes).to eq([[:after_end, { date: "Dec 15, 2026" }]])
    end
  end

  context "with two stocks that are both younger than a year" do
    before { [nvda, amd].each { |asset| seed_closes(asset, from: Date.new(2026, 3, 2), to: Date.new(2026, 12, 21)) } }

    it "names both as the reason for the blank 52-week distance" do
      expect(page("NVDA", "AMD").notes.last(2)).to eq(
        %w[NVDA AMD].map { |symbol| [:year_range_short, { symbol: symbol, date: "Dec 21, 2026" }] }
      )
    end
  end

  context "with two stocks that never traded on the same day" do
    before do
      seed_closes(nvda, from: Date.new(2016, 1, 4), to: Date.new(2021, 1, 4))
      seed_closes(amd, from: Date.new(2022, 1, 3), to: Date.new(2026, 12, 21))
    end

    it "has no page" do
      expect { page("NVDA", "AMD") }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end
end
