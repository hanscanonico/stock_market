# frozen_string_literal: true

require "rails_helper"

RSpec.describe Holding, type: :model do
  describe "associations" do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to belong_to(:asset).without_validating_presence }
  end

  describe "validations" do
    it "is valid with valid attributes" do
      holding = build(:holding)
      expect(holding).to be_valid
    end

    it "validates asset_type inclusion" do
      validators = Holding.validators.map(&:class)
      expect(validators).to include(ActiveModel::Validations::InclusionValidator)
    end

    it "requires shares > 0" do
      holding = build(:holding, shares: 0)
      expect(holding).not_to be_valid
      expect(holding.errors[:shares]).to be_present
    end

    it "requires shares to be positive" do
      holding = build(:holding, shares: -1)
      expect(holding).not_to be_valid
    end

    it "requires average_price >= 0" do
      holding = build(:holding, average_price: -1)
      expect(holding).not_to be_valid
    end

    it "allows average_price of 0" do
      holding = build(:holding, average_price: 0)
      expect(holding).to be_valid
    end

    it "enforces one position per user per asset" do
      user = create(:user)
      stock = create(:stock)
      create(:holding, user: user, asset: stock)
      duplicate = build(:holding, user: user, asset: stock)
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:asset_id]).to be_present
    end
  end

  describe "calculation methods" do
    let(:stock) { create(:stock) }
    let(:holding) { create(:holding, asset: stock, shares: 10, average_price: 100) }

    describe "#total_cost" do
      it "returns shares * average_price" do
        expect(holding.total_cost).to eq(1000)
      end
    end

    describe "#current_value" do
      context "with no current_price" do
        it "returns nil" do
          allow(stock).to receive(:current_price).and_return(nil)
          allow(holding).to receive(:asset).and_return(stock)
          expect(holding.current_value).to be_nil
        end
      end

      it "returns shares * current_price" do
        allow(stock).to receive(:current_price).and_return(150)
        allow(holding).to receive(:asset).and_return(stock)
        expect(holding.current_value).to eq(1500)
      end
    end

    describe "#gain_loss" do
      context "with no current_price" do
        it "returns nil" do
          allow(stock).to receive(:current_price).and_return(nil)
          allow(holding).to receive(:asset).and_return(stock)
          expect(holding.gain_loss).to be_nil
        end
      end

      it "returns current_value - total_cost" do
        allow(stock).to receive(:current_price).and_return(150)
        allow(holding).to receive(:asset).and_return(stock)
        expect(holding.gain_loss).to eq(500)
      end
    end

    describe "#gain_loss_percent" do
      context "with no current_price" do
        it "returns nil" do
          allow(stock).to receive(:current_price).and_return(nil)
          allow(holding).to receive(:asset).and_return(stock)
          expect(holding.gain_loss_percent).to be_nil
        end
      end

      context "with zero total_cost" do
        it "returns 0" do
          h = build(:holding, shares: 10, average_price: 0)
          allow(h).to receive(:current_value).and_return(100)
          allow(h).to receive(:gain_loss).and_return(100)
          expect(h.gain_loss_percent).to eq(0)
        end
      end

      it "returns percentage gain" do
        allow(stock).to receive(:current_price).and_return(150)
        allow(holding).to receive(:asset).and_return(stock)
        expect(holding.gain_loss_percent).to eq(50.0)
      end
    end
  end
end
