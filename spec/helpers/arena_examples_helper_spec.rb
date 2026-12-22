# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaExamplesHelper do
  before { helper.extend(ArenaHelper) }

  def said(held:, since:)
    stance = Arena::Stance.new(held: held, since: since)
    [helper.arena_stance(stance), helper.arena_stance_sentence(stance, on: Date.new(2025, 4, 30))]
  end

  it "gives the day the strategy bought what it holds" do
    expect(said(held: true, since: Date.new(2025, 4, 1)))
      .to eq(["holding since Apr 1, 2025",
              "At the close of Apr 30, 2025, this strategy was invested, after buying on Apr 1, 2025."])
  end

  it "gives the day it went back to cash" do
    expect(said(held: false, since: Date.new(2025, 4, 1)))
      .to eq(["in cash since Apr 1, 2025",
              "At the close of Apr 30, 2025, this strategy was in cash, after selling on Apr 1, 2025."])
  end

  it "gives no date before the first trade" do
    expect(said(held: false, since: nil))
      .to eq(["in cash, no trade yet", "At the close of Apr 30, 2025, this strategy was in cash and had not traded yet."])
  end
end
