# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SnapshotService do
  it "replaces the day's value if the turn runs again", :aggregate_failures do
    monday = Date.new(2026, 12, 14)
    round = create(:arena_round, started_on: monday, cash_balance: 10_000)
    [monday, monday + 1].each { |on| described_class.call(round: round, on: on) }
    round.update!(cash_balance: 9_990)

    expect(described_class.call(round: round, on: monday + 1)).to eq(9_990)
    expect(round.snapshots.order(:date).pluck(:date, :total_value)).to eq([[monday, 10_000], [monday + 1, 9_990]])
  end
end
