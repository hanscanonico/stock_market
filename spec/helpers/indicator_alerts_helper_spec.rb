# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorAlertsHelper do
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
