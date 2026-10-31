# frozen_string_literal: true

require "rails_helper"

RSpec.describe ScreenerCriteria do
  subject(:criteria) do
    described_class.new(
      indicator_kind: "rsi",
      period: 14,
      output: "value",
      comparator: "is_above",
      threshold: 70
    )
  end

  describe "validations" do
    it "is valid with a complete threshold-based criteria" do
      expect(criteria).to be_valid
    end

    it "is valid with a series-based criteria" do
      criteria = described_class.new(
        indicator_kind: "macd",
        period: 26,
        output: "macd",
        comparator: "crosses_above",
        compare_kind: "macd",
        compare_period: 26,
        compare_output: "signal"
      )
      expect(criteria).to be_valid
    end

    context "with an indicator kind outside the registry" do
      before { criteria.indicator_kind = "not_an_indicator" }

      it "is invalid" do
        expect(criteria).not_to be_valid
        expect(criteria.errors[:indicator_kind]).to be_present
      end
    end

    context "with an invalid output for the kind" do
      before { criteria.output = "not_a_real_output" }

      it "is invalid" do
        expect(criteria).not_to be_valid
        expect(criteria.errors[:output]).to be_present
      end
    end

    context "when both threshold and compare_kind are set" do
      before do
        criteria.threshold = 70
        criteria.compare_kind = "rsi"
      end

      it "is invalid (ambiguous_right_branch)" do
        expect(criteria).not_to be_valid
        expect(criteria.errors[:base]).to be_present
      end
    end

    context "when neither threshold nor compare_kind is set" do
      before do
        criteria.threshold = nil
        criteria.compare_kind = nil
      end

      it "is invalid (missing_right_branch)" do
        expect(criteria).not_to be_valid
        expect(criteria.errors[:base]).to be_present
      end
    end

    context "with a compare_kind outside the registry" do
      before do
        criteria.threshold = nil
        criteria.compare_kind = "not_an_indicator"
      end

      it "is invalid" do
        expect(criteria).not_to be_valid
        expect(criteria.errors[:compare_kind]).to be_present
      end
    end

    it "does not fire the quota check" do
      expect(criteria.errors[:base].to_s).not_to include("quota")
      criteria.valid?
      expect(criteria.errors[:base].to_s).not_to include("quota")
    end
  end

  describe "#auto_set_single_output" do
    it "auto-fills output for single-output indicators (e.g. RSI)" do
      c = described_class.new(indicator_kind: "rsi", period: 14, comparator: "is_above", threshold: 70)
      c.valid?
      expect(c.output).to eq("value")
    end
  end

  describe "#params" do
    it "defaults to an empty hash" do
      expect(described_class.new.params).to eq({})
    end

    it "accepts a hash" do
      c = described_class.new(params: { "step" => 0.02 })
      expect(c.params).to eq({ "step" => 0.02 })
    end
  end
end
