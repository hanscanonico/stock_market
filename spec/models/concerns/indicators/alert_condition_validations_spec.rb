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

  describe "what is left out" do
    def messages(**attributes)
      build(:indicator_alert, **attributes).tap(&:valid?).errors.full_messages
    end

    it "names each missing choice once, in the order of the form" do
      expect(messages(indicator_kind: "", period: nil, output: "", comparator: nil, threshold: nil))
        .to eq(["Indicator can't be blank", "Condition can't be blank", "A threshold or a comparison indicator is required"])
    end

    it "says so in French too" do
      expect(I18n.with_locale(:fr) { messages(indicator_kind: nil, output: nil, comparator: nil, threshold: nil) })
        .to eq(["Indicateur ne peut pas être vide", "Condition doit être remplie",
                "Un seuil ou un indicateur de comparaison est obligatoire"])
    end

    it "asks once for the metric of an indicator that has several" do
      expect(messages(indicator_kind: "macd", period: nil, output: "")).to eq(["Metric can't be blank"])
    end
  end

  describe "indicator_kind_is_alertable" do
    it "rejects an indicator outside the registry" do
      alert = build(:indicator_alert, indicator_kind: "not_an_indicator", output: "value")

      expect(alert).not_to be_valid
      expect(alert.errors).to be_added(:indicator_kind, :not_alertable)
    end

    it "accepts every indicator in the registry" do
      IndicatorConfig::REGISTRY.each_value do |config|
        alert = build(:indicator_alert, indicator_kind: config.kind.to_s, period: config.selectable_periods.first,
                                        output: config.alert_outputs.keys.first)

        expect(alert).to be_valid, "#{config.kind}: #{alert.errors.full_messages.to_sentence}"
      end
    end
  end

  describe "output_valid_for_kind" do
    it "rejects an output that is not a metric of the indicator" do
      alert = build(:indicator_alert, :macd, output: "value")

      expect(alert).not_to be_valid
      expect(alert.errors).to be_added(:output, :invalid)
    end

    it "rejects a lagging output, which the forms never offer" do
      alert = build(:indicator_alert, indicator_kind: "ichimoku", period: nil, output: "chikou")

      expect(alert).not_to be_valid
      expect(alert.errors).to be_added(:output, :invalid)
    end
  end

  describe "period_valid_for_kind" do
    it "rejects a missing period on an indicator that takes one" do
      alert = build(:indicator_alert, indicator_kind: "sma", period: nil, output: "value")

      expect(alert).not_to be_valid
      expect(alert.errors).to be_added(:period, :invalid)
    end

    it "rejects a period the indicator does not declare" do
      alert = build(:indicator_alert, indicator_kind: "sma", period: 5, output: "value")

      expect(alert).not_to be_valid
      expect(alert.errors).to be_added(:period, :invalid)
    end

    it "ignores the period of an indicator with a fixed period" do
      alert = build(:indicator_alert, :macd, period: nil)

      expect(alert).to be_valid
    end
  end

  describe "exactly_one_right_branch" do
    it "rejects having both a threshold and a compare series" do
      alert = build(:indicator_alert, threshold: 70, compare_kind: "sma", compare_period: 50, compare_output: "value")

      expect(alert).not_to be_valid
      expect(alert.errors).to be_added(:base, :ambiguous_right_branch)
    end

    it "rejects having neither a threshold nor a compare series" do
      alert = build(:indicator_alert, threshold: nil, compare_kind: nil)

      expect(alert).not_to be_valid
      expect(alert.errors).to be_added(:base, :missing_right_branch)
    end
  end

  describe "compare series validations" do
    it "rejects a compare indicator outside the registry" do
      alert = build(:indicator_alert, :series_comparison, compare_kind: "not_an_indicator")

      expect(alert).not_to be_valid
      expect(alert.errors).to be_added(:compare_kind, :not_alertable)
    end

    it "rejects a missing compare period on an indicator that takes one" do
      alert = build(:indicator_alert, :series_comparison, compare_kind: "sma", compare_period: nil,
                                                          compare_output: "value")

      expect(alert).not_to be_valid
      expect(alert.errors).to be_added(:compare_period, :invalid)
    end

    it "rejects a compare_output that is not a metric of the compare indicator" do
      alert = build(:indicator_alert, :series_comparison, compare_kind: "sma", compare_output: "bogus")

      expect(alert).not_to be_valid
      expect(alert.errors).to be_added(:compare_output, :invalid)
    end

    it "accepts the price pseudo-series without a compare_output metric check" do
      alert = build(:indicator_alert, :series_comparison, compare_kind: "price", compare_period: nil,
                                                          compare_output: nil)

      expect(alert).to be_valid
    end
  end
end
