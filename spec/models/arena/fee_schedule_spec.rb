# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::FeeSchedule do
  describe ".for" do
    it "returns commission-free, low-slippage fees for stocks" do
      fees = described_class.for("stock")
      expect(fees.commission_bps).to eq(0)
      expect(fees.slippage_bps).to eq(5)
    end

    it "returns higher commission for crypto" do
      expect(described_class.for("crypto").commission_bps).to eq(25)
    end

    it "falls back to the default for unknown categories" do
      expect(described_class.for("mystery")).to eq(described_class::DEFAULT)
    end
  end

  describe ".buy" do
    it "acquires fewer shares than the raw notional due to slippage and commission" do
      result = described_class.buy(cash: 10_000, close: 100, fees: described_class.for("crypto"))

      expect(result.shares).to be < 100
      expect(result.cost).to eq(10_000)
      expect(result.fee).to be_positive
    end

    context "with a frictionless schedule" do
      it "charges no fee and buys the exact notional" do
        result = described_class.buy(cash: 10_000, close: 100, fees: described_class::FRICTIONLESS)

        expect(result.shares).to eq(100)
        expect(result.fee).to eq(0)
      end
    end
  end

  describe ".entry_fee" do
    it "matches the fee charged by .buy for the same shares and close" do
      fees = described_class.for("stock")
      buy_result = described_class.buy(cash: 1_000, close: 100, fees: fees)
      entry_fee = described_class.entry_fee(shares: buy_result.shares, close: 100, fees: fees)

      expect(entry_fee).to be_within(0.0001).of(buy_result.fee)
    end

    context "with a frictionless schedule" do
      it "returns zero" do
        fee = described_class.entry_fee(shares: 10, close: 100, fees: described_class::FRICTIONLESS)
        expect(fee).to eq(0)
      end
    end
  end

  describe ".sell" do
    it "returns proceeds below the raw notional due to slippage and commission" do
      result = described_class.sell(shares: 100, close: 100, fees: described_class.for("crypto"))

      expect(result.proceeds).to be < 10_000
      expect(result.fee).to be_positive
    end
  end
end
