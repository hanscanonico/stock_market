# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SettledValuesJob do
  it "values the holdings of every settled round without them, one failure apart", :aggregate_failures do
    failing, valued = create_list(:arena_round, 2, :settled)
    [failing, valued].each { |round| create(:arena_position, round: round) }
    allow(Arena::SettledValuesService).to receive(:call).and_call_original
    allow(Arena::SettledValuesService).to receive(:call).with(round: failing).and_raise("no closes")
    allow(Rails.logger).to receive(:error)

    described_class.perform_now

    expect(Arena::SettledValuesService).to have_received(:call).with(round: valued)
    expect(Rails.logger).to have_received(:error).with(/round=#{failing.id} failed: no closes/)
  end
end
