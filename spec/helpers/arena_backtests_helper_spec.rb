# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaBacktestsHelper do
  describe "#arena_late_starts" do
    it "gives a range, or a single amount if every start ended with the same one", :aggregate_failures do
      expect(helper.arena_late_starts(low: 90_000, high: 130_000, days: 20)).to include("between $90,000 and $130,000")
      expect(helper.arena_late_starts(low: 64_655.1, high: 64_655.3, days: 20))
        .to eq("Started up to 20 days later, the same rules ended with $64,655 every time.")
    end
  end
end
