# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Standing do
  describe ".of" do
    let(:monday) { Date.new(2026, 12, 14) }

    def round_valued(values)
      create(:arena_round, starting_cash: 10_000, started_on: monday).tap do |round|
        values.each { |on, value| create(:arena_snapshot, round: round, date: on, total_value: value) }
      end
    end

    it "takes each round's value on its own last turn", :aggregate_failures do
      ahead = round_valued(monday + 1 => 9_900, monday + 2 => 10_500, monday => 9_990)
      behind = round_valued(monday => 9_990, monday + 1 => 9_800)
      standings = described_class.of([ahead, behind])

      expect(standings[ahead.id]).to have_attributes(round: ahead, on: monday + 2, value: 10_500, return_pct: 5)
      expect(standings[behind.id]).to have_attributes(round: behind, on: monday + 1, value: 9_800, return_pct: -2)
    end

    it "leaves out a round without a turn yet" do
      expect(described_class.of([round_valued({})])).to eq({})
    end
  end
end
