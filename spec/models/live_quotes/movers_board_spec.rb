# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotes::MoversBoard do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  def write(*symbols, at: Time.current) = described_class.write(market_movers(gainers: symbols.map { |symbol| market_mover(symbol, at: at) }))

  it "gives back the movers for half an hour", :aggregate_failures do
    write("SA")
    expect(described_class.read.symbols).to eq(%w[SA])

    travel(31.minutes) { expect(described_class.read).to be_nil }
  end

  it "never goes back to an older ranking, nor to an empty one", :aggregate_failures do
    write("SA")

    travel(1.minute) do
      write("OLD", at: 5.minutes.ago)
      expect(described_class.read).to have_attributes(symbols: %w[SA], fetched_at: Time.current)

      write
      expect(described_class.read.symbols).to eq(%w[SA])
    end
  end

  it "keeps an empty answer" do
    write

    expect(described_class.read.symbols).to eq([])
  end

  it "asks once, until the answer has come", :aggregate_failures do
    2.times { described_class.ask }
    expect(RefreshMarketMoversJob).to have_been_enqueued.once
    expect(described_class).to be_awaited

    write("SA")
    expect(described_class).not_to be_awaited
  end

  it "asks for nothing during a pause" do
    LiveQuotes::Board.pause(1.minute)
    described_class.ask

    expect(RefreshMarketMoversJob).not_to have_been_enqueued
  end

  it "holds nothing with the feature switched off" do
    write("SA")
    Flipper.disable(:live_quotes)

    expect(described_class.read).to be_nil
  end
end
