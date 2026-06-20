# frozen_string_literal: true

require "rails_helper"

# Exercised through IndicatorAlert, which includes the concern.
RSpec.describe Indicators::AlertConditionValidations do
  describe "auto_set_single_output" do
    it "fills in the only metric for a single-output indicator" do
      alert = build(:indicator_alert, indicator_kind: "rsi", output: nil)
      alert.valid?

      expect(alert.output).to eq("value")
    end

    it "leaves output untouched for multi-output indicators" do
      alert = build(:indicator_alert, :macd, output: nil)
      alert.valid?

      expect(alert.output).to be_blank
    end
  end

  describe "indicator_kind_is_alertable" do
    it "rejects an indicator with no alert metrics" do
      alert = build(:indicator_alert, indicator_kind: "atr", output: "value")

      expect(alert).to be_invalid
      expect(alert.errors).to be_added(:indicator_kind, :not_alertable)
    end
  end

  describe "output_valid_for_kind" do
    it "rejects an output that is not a metric of the indicator" do
      alert = build(:indicator_alert, :macd, output: "value")

      expect(alert).to be_invalid
      expect(alert.errors).to be_added(:output, :invalid)
    end
  end

  describe "exactly_one_right_branch" do
    it "rejects having both a threshold and a compare series" do
      alert = build(:indicator_alert, threshold: 70, compare_kind: "sma", compare_period: 50, compare_output: "value")

      expect(alert).to be_invalid
      expect(alert.errors).to be_added(:base, :ambiguous_right_branch)
    end

    it "rejects having neither a threshold nor a compare series" do
      alert = build(:indicator_alert, threshold: nil, compare_kind: nil)

      expect(alert).to be_invalid
      expect(alert.errors).to be_added(:base, :missing_right_branch)
    end
  end

  describe "compare series validations" do
    it "rejects a non-alertable compare indicator" do
      alert = build(:indicator_alert, :series_comparison, compare_kind: "atr")

      expect(alert).to be_invalid
      expect(alert.errors).to be_added(:compare_kind, :not_alertable)
    end

    it "rejects a compare_output that is not a metric of the compare indicator" do
      alert = build(:indicator_alert, :series_comparison, compare_kind: "sma", compare_output: "bogus")

      expect(alert).to be_invalid
      expect(alert.errors).to be_added(:compare_output, :invalid)
    end

    it "accepts the price pseudo-series without a compare_output metric check" do
      alert = build(:indicator_alert, :series_comparison, compare_kind: "price", compare_period: nil,
                                                          compare_output: nil)

      expect(alert).to be_valid
    end
  end
end
