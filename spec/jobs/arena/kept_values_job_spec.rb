# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::KeptValuesJob do
  it "values the first purchases of every round due, one failure apart", :aggregate_failures do
    failing, valued = create_list(:arena_round, 2, :settled)
    [failing, valued].each { |round| create(:arena_trade, round: round) }
    allow(Arena::KeptValueService).to receive(:call).and_call_original
    allow(Arena::KeptValueService).to receive(:call).with(round: failing).and_raise("no closes")
    allow(Rails.logger).to receive(:error)

    described_class.perform_now

    expect(Arena::KeptValueService).to have_received(:call).with(round: valued)
    expect(Rails.logger).to have_received(:error).with(/round=#{failing.id} failed: no closes/)
  end
end
