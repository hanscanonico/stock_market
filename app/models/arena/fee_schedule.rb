# frozen_string_literal: true

require "bigdecimal"
require "bigdecimal/util"

module Arena
  # Per-category trading cost charged on every executed buy/sell — the turnover
  # penalty that makes the contest meaningful. Two components, in basis points
  # (1 bp = 0.01%): an explicit commission and an implicit spread/slippage
  # (since daily bars have no bid/ask, buys execute a hair above the close and
  # sells a hair below).
  module FeeSchedule
    Fees = Struct.new(:commission_bps, :slippage_bps, keyword_init: true)
    Buy  = Struct.new(:shares, :cost, :fee, keyword_init: true)
    Sell = Struct.new(:proceeds, :fee, keyword_init: true)

    SCHEDULE = {
      "stock" => Fees.new(commission_bps: 0, slippage_bps: 5),
      "etf" => Fees.new(commission_bps: 0, slippage_bps: 5),
      "index" => Fees.new(commission_bps: 0, slippage_bps: 5),
      "crypto" => Fees.new(commission_bps: 25, slippage_bps: 20),
      "foreign_exchange" => Fees.new(commission_bps: 0, slippage_bps: 10),
      "commodity" => Fees.new(commission_bps: 5, slippage_bps: 10),
      "bond" => Fees.new(commission_bps: 5, slippage_bps: 10)
    }.freeze

    DEFAULT = Fees.new(commission_bps: 10, slippage_bps: 10)
    FRICTIONLESS = Fees.new(commission_bps: 0, slippage_bps: 0)
    BPS = 10_000.0

    def self.for(category)
      SCHEDULE.fetch(category.to_s, DEFAULT)
    end

    # Shares acquired for +cash+ at +close+, net of commission + slippage.
    def self.buy(cash:, close:, fees:)
      cash = cash.to_d
      eff = close.to_d * (1 + (fees.slippage_bps / BPS))
      shares = cash / (eff * (1 + (fees.commission_bps / BPS)))
      Buy.new(shares: shares, cost: cash, fee: cash - (shares * close.to_d))
    end

    # Fee paid to open a position of +shares+ at +close+ (commission + slippage).
    def self.entry_fee(shares:, close:, fees:)
      gross = shares.to_d * close.to_d
      (gross * (1 + (fees.slippage_bps / BPS)) * (1 + (fees.commission_bps / BPS))) - gross
    end

    # Cash proceeds from selling +shares+ at +close+, net of commission + slippage.
    def self.sell(shares:, close:, fees:)
      shares = shares.to_d
      eff = close.to_d * (1 - (fees.slippage_bps / BPS))
      proceeds = shares * eff * (1 - (fees.commission_bps / BPS))
      Sell.new(proceeds: proceeds, fee: (shares * close.to_d) - proceeds)
    end
  end
end
