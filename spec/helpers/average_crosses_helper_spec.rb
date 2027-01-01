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

  describe "the years under the chart" do
    helper ArticlesHelper

    def short_names(*years)
      crosses = years.flat_map { |year| [cross(Date.new(year, 3, 1), false), cross(Date.new(year, 9, 1), true)] }
      result = Struct.new(:crosses).new(crosses)
      helper.crosses_chart_words(AverageCrosses::IndexPage::Index.new(name: "S&P 500", symbol: "^GSPC", result: result))[:short_names]
    end

    def cross(date, golden) = Articles::AverageCrossesService::Cross.new(date: date, golden: golden, close: 100.0, changes: [])

    it "names the first cross of each decade" do
      expect(short_names(1994, 1998, 2001, 2002, 2015)).to eq([1994, nil, 2001, nil, 2015])
    end

    it "names one every twenty years over a long history" do
      expect(short_names(1929, 1932, 1941, 1957, 1960, 1990)).to eq([1929, nil, 1941, nil, 1960, 1990])
    end
  end
end
