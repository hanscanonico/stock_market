# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena strategy picks" do
  before { allow(Arena::StrategyOutcomesService).to receive(:call).and_call_original }

  it "computes them for the whole page" do
    get alpha_arena_path

    expect(Arena::StrategyOutcomesService).to have_received(:call).once
  end

  it "skips them for a change of round length, which only replaces the leaderboard" do
    get alpha_arena_path(horizon: "month"), headers: { "Turbo-Frame" => "arena_leaderboard" }

    expect(Arena::StrategyOutcomesService).not_to have_received(:call)
  end
end
