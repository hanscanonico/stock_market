# frozen_string_literal: true

require "rails_helper"

RSpec.describe RefreshWeekPricesJob do
  include_context "with live quotes"

  let(:week) { live_week("AAPL", [[1, 10.0]]) }

  before { allow(PriceSources::YahooWeekPricesService).to receive(:call).with(symbol: "AAPL").and_return(week) }

  it "keeps the prices, which are no longer awaited", :aggregate_failures do
    LiveQuotes::WeekBoard.ask("AAPL")
    described_class.perform_now("AAPL")

    expect(LiveQuotes::WeekBoard.read("AAPL")).to eq(week)
    expect(LiveQuotes::WeekBoard).not_to be_awaited("AAPL")
  end

  it "counts as one of the minute's requests" do
    LiveQuotes::Board::REQUESTS_PER_MINUTE.times { LiveQuotes::Board.request_allowed? }
    described_class.perform_now("AAPL")

    expect(PriceSources::YahooWeekPricesService).not_to have_received(:call)
  end
end
