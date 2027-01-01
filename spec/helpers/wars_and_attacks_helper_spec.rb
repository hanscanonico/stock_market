# frozen_string_literal: true

require "rails_helper"

RSpec.describe WarsAndAttacksHelper do
  let(:outcome) { EventOutcome.of([1.0, -1.0, 2.0]) }
  let(:common) { MarketEvents::Chance.new(1, 0, [2] * 10) }
  let(:rare) { MarketEvents::Chance.new(1, 0, [0] * 10) }

  def page_with(month:, year:)
    rows = { month: month, year: year }.transform_values do |chance|
      WarsAndAttacks::CasesService::Row.new(horizon: nil, sessions: nil, cases: outcome, any: outcome, chance: nil,
                                            rise_chance: chance)
    end
    instance_double(WarsAndAttacks::IndexPage, first_date: Date.new(1940, 5, 9), row: nil).tap do |page|
      rows.each { |horizon, row| allow(page).to receive(:row).with(horizon).and_return(row) }
    end
  end

  describe "#war_answer" do
    context "when chance gives both easily" do
      it "says the gaps are about what any day gave" do
        expect(helper.war_answer(page_with(month: common, year: common))).to end_with("Both are about what any day gave.")
      end
    end

    it "says nothing of the kind with a rare gap or no test", :aggregate_failures do
      expect(helper.war_answer(page_with(month: common, year: rare))).not_to include("Both are about")
      expect(helper.war_answer(page_with(month: nil, year: common))).not_to include("Both are about")
    end
  end
end
