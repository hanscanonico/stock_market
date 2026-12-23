# frozen_string_literal: true

require "rails_helper"

RSpec.describe InvestmentSimulationHelper do
  describe "#simulation_value_class" do
    it "returns positive for positive values" do
      expect(helper.simulation_value_class(100)).to eq("positive")
    end

    it "returns negative for negative values" do
      expect(helper.simulation_value_class(-50)).to eq("negative")
    end

    it "returns positive for zero" do
      expect(helper.simulation_value_class(0)).to eq("positive")
    end
  end

  describe "#formatted_gain_loss" do
    it "formats positive gain with plus sign" do
      expect(helper.formatted_gain_loss(1234.56)).to eq("+$1,234.56")
    end

    it "formats negative loss without extra sign" do
      expect(helper.formatted_gain_loss(-500.00)).to eq("-$500.00")
    end

    it "formats zero with plus sign" do
      expect(helper.formatted_gain_loss(0)).to eq("+$0.00")
    end
  end

  describe "#formatted_return_percent" do
    it "formats positive return with plus sign" do
      expect(helper.formatted_return_percent(25.5)).to eq("+25.50%")
    end

    it "formats negative return without extra sign" do
      expect(helper.formatted_return_percent(-10.25)).to eq("-10.25%")
    end

    it "writes a loss rounded to zero as zero" do
      expect(helper.formatted_return_percent(-0.004.round(2))).to eq("+0.00%")
    end
  end

  describe "#return_difference" do
    let(:main_result) { { gain_loss_percent: 25.0 } }
    let(:comparison_result) { { gain_loss_percent: 15.0 } }

    it "calculates return difference" do
      expect(helper.return_difference(main_result, comparison_result)).to eq(10.0)
    end
  end

  describe "#value_difference" do
    let(:main_result) { { final_value: 10_000.0 } }
    let(:comparison_result) { { final_value: 8000.0 } }

    it "calculates value difference" do
      expect(helper.value_difference(main_result, comparison_result)).to eq(2000.0)
    end
  end

  describe "#return_difference_class" do
    context "when main outperforms comparison" do
      it "returns positive" do
        main = { gain_loss_percent: 20.0 }
        comparison = { gain_loss_percent: 10.0 }
        expect(helper.return_difference_class(main, comparison)).to eq("positive")
      end
    end

    context "when comparison outperforms main" do
      it "returns negative" do
        main = { gain_loss_percent: 5.0 }
        comparison = { gain_loss_percent: 15.0 }
        expect(helper.return_difference_class(main, comparison)).to eq("negative")
      end
    end
  end

  describe "#simulation_limit_notice_class" do
    context "when limit is reached" do
      it "returns class with limit-reached" do
        expect(helper.simulation_limit_notice_class(true)).to eq("simulation-limit-notice limit-reached")
      end
    end

    context "when limit is not reached" do
      it "returns base class" do
        expect(helper.simulation_limit_notice_class(false)).to eq("simulation-limit-notice")
      end
    end
  end
end
