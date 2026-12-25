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

  describe "the messages" do
    def messages(model, locale, **attributes)
      record = model.new(**attributes)
      record.validate
      I18n.with_locale(locale) { record.errors.full_messages - other_messages(model) }
    end

    def other_messages(model) = model.new(indicator_kind: "rsi", period: 14, comparator: "is_above", threshold: 1).tap(&:validate).errors.full_messages

    [IndicatorAlert, SavedScreener, ScreenerCriteria, Arena::Rule].each do |model|
      it "name each choice missing from #{model.name} once, in the order of the form", :aggregate_failures do
        expect(messages(model, :en)).to eq(["Indicator can't be blank", "Condition can't be blank", "The comparison needs a number or an indicator"])
        expect(messages(model, :fr)).to eq(["Indicateur ne peut pas être vide", "Condition doit être remplie",
                                            "La comparaison demande un nombre ou un indicateur"])
      end

      it "refuse both sides at once in #{model.name}", :aggregate_failures do
        both = { indicator_kind: "rsi", period: 14, comparator: "is_above", threshold: 1, compare_kind: "price" }

        expect(messages(model, :en, **both)).to eq(["The comparison takes a number or an indicator, not both"])
        expect(messages(model, :fr, **both)).to eq(["La comparaison prend un nombre ou un indicateur, pas les deux"])
      end

      it "refuse a name that #{model.name} doesn't know", :aggregate_failures do
        indicators = { indicator_kind: "nope", output: "value", comparator: "is_above", compare_kind: "nope" }
        lines = { indicator_kind: "macd", output: "nope", comparator: "is_above", compare_kind: "macd", compare_output: "nope" }

        expect(messages(model, :en, **indicators))
          .to eq(["Indicator is not one of the choices on offer", "Comparison indicator is not one of the choices on offer"])
        expect(messages(model, :fr, **indicators))
          .to eq(["Indicateur ne fait pas partie des choix proposés", "Indicateur de comparaison ne fait pas partie des choix proposés"])
        expect(messages(model, :en, **lines))
          .to eq(["Line is not one of the lines of this indicator", "Comparison line is not one of the lines of this indicator"])
        expect(messages(model, :fr, **lines))
          .to eq(["Ligne n'est pas une ligne de cet indicateur", "Ligne de comparaison n'est pas une ligne de cet indicateur"])
      end
    end

    it "ask once for the metric of an indicator that has several" do
      expect(messages(ScreenerCriteria, :en, indicator_kind: "macd", comparator: "is_above", threshold: 0)).to eq(["Line can't be blank"])
    end

    it "say in French which line and which value they need", :aggregate_failures do
      expect(messages(IndicatorAlert, :fr, indicator_kind: "macd", comparator: "is_above", threshold: 0)).to eq(["Ligne doit être remplie"])
      expect(messages(IndicatorAlert, :fr, indicator_kind: "rsi", period: 14, comparator: "is_above", threshold: 10**12))
        .to eq(["Valeur doit être un nombre compris entre -999\u00a0999\u00a0999\u00a0999 et\u00a0999\u00a0999\u00a0999\u00a0999"])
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
    it "takes any number of days that the bars it reads can settle", :aggregate_failures do
      [2, 9, 250].each { |period| expect(build(:indicator_alert, indicator_kind: "sma", period: period)).to be_valid }

      [nil, 0, 1, 251].each do |period|
        alert = build(:indicator_alert, indicator_kind: "sma", period: period)
        expect(alert).not_to be_valid
        expect(alert.errors.full_messages).to eq(["Period must be a whole number between 2 and 250 for this indicator"])
      end
    end

    it "still takes every period that the charts offer" do
      IndicatorConfig::REGISTRY.each_value.select(&:takes_period?).each do |config|
        expect(config.selectable_periods).to all(satisfy { |period| config.workable_periods.cover?(period) })
      end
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
      expect(alert.errors).to be_added(:compare_period, :period_out_of_range, min: 2, max: 250)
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
