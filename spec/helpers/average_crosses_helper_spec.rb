# frozen_string_literal: true

require "rails_helper"

RSpec.describe AverageCrossesHelper do
  describe "#cross_year_after_text" do
    let(:outcomes) do
      { golden: [EventOutcome.of([4.0, -1.0])], death: [EventOutcome.of(deaths)], any: [EventOutcome.of([1.0, 2.0, -1.0, 3.0])] }
    end
    let(:deaths) { [2.0] }

    it "says the figures of both crosses, the death crosses first" do
      expect(helper.cross_year_after_text(outcomes)).to start_with("About a year after a death cross, the index was higher in 1 of 1")
    end

    it "takes another sentence with the same figures" do
      expect(helper.cross_year_after_text(outcomes, key: "notable_events.golden_year_after"))
        .to start_with("About a year after a golden cross, the index was higher in 1 of 2 cases. After a death cross, it was higher in 1 of 1")
    end

    context "without a death cross a year old" do
      let(:deaths) { [] }

      it "says nothing" do
        expect(helper.cross_year_after_text(outcomes)).to be_nil
      end
    end
  end
end
