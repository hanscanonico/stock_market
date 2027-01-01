# frozen_string_literal: true

require "rails_helper"

RSpec.describe FedRateCyclesHelper do
  let!(:dates) { seed_fed_market }

  def page = FedRateCycles::IndexPage.build
  def long(date) = I18n.l(date, format: :long)

  it "writes a single target before December 16, 2008, and a range by its top since", :aggregate_failures do
    single = RateDecision.new(date: Date.new(2008, 10, 29), rate: 1.0, previous: 1.5)
    range = RateDecision.new(date: Date.new(2008, 12, 16), rate: 0.25, previous: 1.0)

    expect(helper.fed_turn_rate(single)).to eq("1.00%")
    expect(helper.fed_turn_rate(range)).to eq("0.00–\u20600.25%")
    expect(helper.fed_turn_rate(range, joiner: "")).to eq("0.00–0.25%")
  end

  it "says how far the index went before the latest turn's first month, then looks a year on" do
    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[400], 1.5], [dates[450], 1.25], [dates[690], 1.5]])

    expect(helper.fed_turn_answer(page)).to eq(
      "<strong>The Fed started raising rates again on #{long(dates[690])}.</strong> 9 sessions later, the S&amp;P 500 " \
      "is 0.8% lower. <strong>A year after the first rise, it was higher in 1 case out of 1</strong>, against 100% of " \
      "the time after any day."
    )
  end

  context "when no earlier turn of the kind got there" do
    it "looks no further on" do
      stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[690], 1.5]])

      expect(helper.fed_turn_answer(page)).to end_with("is 0.8% lower.")
    end
  end

  it "tests the latest turn's side against chance at its longest horizon, and says so few prove nothing" do
    stub_const("FedRateCycles::TurnsService::FEWEST_TURNS", 2)

    expect(helper.fed_turn_chance(page)).to match(
      /\AA month later, [\d.]+% of random groups of 2 ordinary days were higher as seldom or less\. Chance .+ But 2 cases prove nothing/
    )
  end

  it "says nothing of chance under five turns" do
    expect(helper.fed_turn_chance(page)).to be_nil
  end

  it "names the decisions taken but not entered yet" do
    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[650], 1.5], [Date.current - 1, nil]])

    expect(helper.fed_turn_missing(page)).to eq("The decision of #{I18n.l(Date.current - 1, format: '%b %-d, %Y')} isn't entered here yet.")
  end
end
