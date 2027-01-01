# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::CloseOrder do
  def asset(symbol, category = "index", currency: "USD")
    Asset.new(symbol: symbol, currency: currency, assetable_type: "Assets::#{category.classify}")
  end

  def first?(watched, traded) = described_class.first?(asset(*watched), than: asset(*traded))

  it "knows that a market closed first if it closes earlier on every day of the year" do
    aggregate_failures do
      expect(first?(["^N225"], ["^GDAXI"])).to be(true)
      expect(first?(["^HSI"], ["^FTSE"])).to be(true)
      expect(first?(["^FTSE"], ["^GSPC"])).to be(true)
      expect(first?(["^GSPC"], ["BTC-USD", "crypto"])).to be(true)
      expect(first?(["^AXJO"], ["^HSI"])).to be(true)
      expect(first?(["^HSI"], ["^AXJO"])).to be(false)
      expect(first?(["^GSPC"], ["^N225"])).to be(false)
    end
  end

  it "doesn't know which closes first where the clocks change apart or the hours moved" do
    aggregate_failures do
      expect(first?(["^AXJO"], ["^N225"])).to be(false)
      expect(first?(["^N225"], ["^AXJO"])).to be(false)
      expect(first?(["^FTSE"], ["^FCHI"])).to be(false)
      expect(first?(["^FCHI"], ["^FTSE"])).to be(false)
      expect(first?(["^OMXSPI"], ["^FCHI"])).to be(true)
      expect(first?(["^BVSP"], ["^GSPC"])).to be(false)
      expect(first?(["^GSPC"], ["^BVSP"])).to be(false)
      expect(first?(["^GSPTSE"], ["^GSPC"])).to be(false)
      expect(first?(["^GSPC"], ["^MXX"])).to be(false)
    end
  end

  it "puts futures after Asia and around the close of Europe and New York, currencies with coins in winter" do
    aggregate_failures do
      expect(first?(["^N225"], ["GC=F", "commodity"])).to be(true)
      expect(first?(["^FTSE"], ["GC=F", "commodity"])).to be(false)
      expect(first?(["GC=F", "commodity"], ["^GSPC"])).to be(false)
      expect(first?(["^GSPC"], ["GC=F", "commodity"])).to be(false)
      expect(first?(["^GSPC"], ["EURUSD=X", "foreign_exchange"])).to be(true)
      expect(first?(["EURUSD=X", "foreign_exchange"], ["BTC-USD", "crypto"])).to be(false)
    end
  end

  it "reads the same day within one session, the VIX's with New York's shares" do
    aggregate_failures do
      expect(first?(["QQQ", "etf"], ["SPY", "etf"])).to be(true)
      expect(first?(["^VIX"], ["SPY", "etf"])).to be(true)
      expect(first?(["MC.PA", "stock"], ["^AEX"])).to be(true)
      expect(first?(["BTC-USD", "crypto"], ["ETH-USD", "crypto"])).to be(true)
    end
  end

  it "knows nothing of a market it has no hours for, nor of the Treasury yields" do
    aggregate_failures do
      expect(first?(["7203.T", "stock"], ["^GSPC"])).to be(false)
      expect(first?(["^GSPC"], ["7203.T", "stock"])).to be(false)
      expect(first?(["^TNX", "interest_rate"], ["SPY", "etf"])).to be(false)
      expect(first?(["^TNX", "interest_rate"], ["^TYX", "interest_rate"])).to be(false)
    end
  end

  it "has the hours of every exchange that the site quotes" do
    quoted = %w[stock etf index commodity foreign_exchange crypto].flat_map do |category|
      SymbolsNames.load_names(category).keys.map { asset(it, category) }
    end
    expect(quoted.reject { described_class.session_of(it) }.map(&:symbol)).to be_empty
  end

  it "has every close of the day before set before any close of the day" do
    day = Date.new(2025, 3, 11)
    sessions = described_class::SESSIONS.values
    expect(sessions.map { it.bounds(day - 1).last }.max).to be < sessions.map { it.bounds(day).first }.min
  end

  it "shares a calendar within a session and across Euronext's cities, not with a currency or a coin" do
    aggregate_failures do
      expect(described_class.same_calendar?(asset("^VIX"), asset("SPY", "etf"))).to be(true)
      expect(described_class.same_calendar?(asset("MC.PA", "stock"), asset("^AEX"))).to be(true)
      expect(described_class.same_calendar?(asset("^FTSE"), asset("^FCHI"))).to be(false)
      expect(described_class.same_calendar?(asset("EURUSD=X", "foreign_exchange"), asset("BTC-USD", "crypto"))).to be(false)
      expect(described_class.same_calendar?(asset("7203.T", "stock"), asset("7203.T", "stock"))).to be(false)
    end
  end
end
