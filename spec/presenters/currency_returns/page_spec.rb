# frozen_string_literal: true

require "rails_helper"

RSpec.describe CurrencyReturns::Page do
  include ActiveSupport::Testing::TimeHelpers

  let(:session) { Date.new(2026, 12, 31) }

  # Each stock is [return in the currency, return in dollars], or nil without a price at the start.
  def page(stocks, dollar: 5.0)
    rows = stocks.each_with_index.map do |figures, i|
      Assets::CurrencyReturnsService::Row.new(symbol: "S#{i}", name: "Stock #{i}", price: 1.0, returns: { year_to_date: returned(figures) })
    end
    allow(Assets::CurrencyReturnsService).to receive(:call).with(currency: "EUR").and_return(
      Assets::CurrencyReturnsService::Result.new(session_date: session, rate: 0.9, dollar_changes: { year_to_date: dollar }, rows: rows)
    )
    described_class.build(currency: "euros")
  end

  def returned(figures) = figures && Assets::CurrencyReturnsService::Return.new(converted: figures.first, dollars: figures.last)

  it "takes the middle of the two central returns for an even number of stocks" do
    expect(page([[1.0, 10.0], [2.0, 20.0], [4.0, 40.0], [9.0, 90.0]])).to have_attributes(compared: 4, median: 3.0, dollar_median: 30.0)
  end

  it "ranks stocks without a figure last, and leaves them out of the count", :aggregate_failures do
    ranked = page([nil, [-3.0, -8.0], [7.0, 2.0]])

    expect(ranked.rows.map(&:symbol)).to eq(%w[S2 S1 S0])
    expect(ranked.compared).to eq(2)
  end

  it "calls a dollar steady once its change reads 0.0%" do
    expect([0.04, -0.04, 0.06, -0.06].map { |change| page([], dollar: change).dollar_direction }).to eq(%i[steady steady gained lost])
  end

  it "counts the stocks that changed sign on the figures as shown", :aggregate_failures do
    expect(page([[4.0, -1.0], [0.06, -0.06], [0.04, -4.0], [5.0, -0.04], [5.0, 1.0], [-4.0, -9.0]]).turned).to eq(2)
    expect(page([[-4.0, 1.0], [4.0, -1.0]], dollar: -5.0).turned).to eq(1)
  end

  it "speaks of the last session's year until the next one is stored" do
    travel_to(Time.utc(2027, 1, 2, 12)) { expect(page([[1.0, 1.0]]).year).to eq(2026) }
  end
end
