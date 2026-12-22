# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorAlertsHelper do
  describe "#alert_condition_summary" do
    def summary(**fields) = helper.alert_condition_summary(ScreenerCriteria.new(output: "value", **fields))

    it "starts with the price an indicator is compared with", :aggregate_failures do
      expect(summary(indicator_kind: "sma", period: 200, comparator: "crosses_below", compare_kind: "price"))
        .to eq("Price (close) crosses above SMA (200)")
      expect(summary(indicator_kind: "sma", period: 200, comparator: "is_above", compare_kind: "price"))
        .to eq("Price (close) is below SMA (200)")
    end

    it "keeps the order of any other alert" do
      expect(summary(indicator_kind: "rsi", period: 14, comparator: "is_below", threshold: 30)).to eq("RSI (14) is below 30")
    end
  end

  describe "#alert_right_operand_type" do
    it "follows the compared indicator without a submitted choice" do
      expect(helper.alert_right_operand_type("adx")).to eq("series")
      expect(helper.alert_right_operand_type("")).to eq("threshold")
    end

    it "keeps the submitted choice over the compared indicator" do
      expect(helper.alert_right_operand_type("adx", chosen: "threshold")).to eq("threshold")
      expect(helper.alert_right_operand_type(nil, chosen: "series")).to eq("series")
    end

    it "ignores a submitted choice the form does not offer" do
      expect(helper.alert_right_operand_type("adx", chosen: "bogus")).to eq("series")
    end
  end
end
