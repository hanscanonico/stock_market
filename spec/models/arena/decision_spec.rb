# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Decision do
  it "can only be read once its words are taken out, so that nobody saves it without them" do
    decision = create(:arena_decision, picks: [{ symbol: "NVDA", asset_id: 1, reason: "Strong trend" }])

    expect(decision.without_words).to be_readonly.and have_attributes(model: nil, rationale: nil, picks: [{ "symbol" => "NVDA", "asset_id" => 1 }])
  end
end
