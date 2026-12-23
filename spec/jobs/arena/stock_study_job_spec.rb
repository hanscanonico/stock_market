# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::StockStudyJob do
  before { allow(Arena::StockStudyService).to receive(:call) }

  it "runs a stock that is due, and skips one renewed while its job was waiting" do
    allow(Arena::StockResult).to receive(:due_symbols).and_return(["KO"])

    %w[KO PEP].each { |symbol| described_class.perform_now(symbol) }

    expect(Arena::StockStudyService).to have_received(:call).once.with(symbol: "KO")
  end

  it "shares the limit of one replay at a time, after everyone else's", :aggregate_failures do
    job = described_class.new("KO")
    settings = Arena::SettingsStudyJob.new("golden_cross", "SPY")

    expect(job.concurrency_key).to eq(settings.concurrency_key)
    expect(job.priority).to be > settings.priority # the lowest goes first
  end
end
