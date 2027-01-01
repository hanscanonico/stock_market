# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ExampleBacktestJob do
  let(:days) { (Date.new(2024, 12, 2)..Date.new(2025, 3, 31)).select(&:on_weekday?) }

  before do
    %w[SPY SHY].each do |symbol|
      seed_asset_values(create(:etf, symbol: symbol), days) { |_day, i| { close: 100 + i, volume: 1_000 + i } }
    end
  end

  it "runs a famous strategy's test, then works out the page of all of them, once", :aggregate_failures do
    allow(Arena::SinceTheBookPage).to receive(:build).and_call_original

    2.times { described_class.perform_now("book_ninety_ten") }

    expect(Arena::Backtest.books.pluck(:example_key, :starts_on)).to eq([["book_ninety_ten", days.second]])
    expect(Arena::SinceTheBookPage).to have_received(:build).once
  end

  it "works out the page of a strategy whose text came after its last close" do
    book = Arena::Book.find("book_ninety_ten")
    allow(book).to receive(:splits_on).and_return(days.last.next_day)
    (Arena::Book.all - [book]).each { |other| store_book_test(other) }

    described_class.perform_now("book_ninety_ten")

    expect(Arena::SinceTheBookPage.build.rows.find { |row| row.book == book }.split).to be_too_recent
  end

  it "leaves the page alone after a classic strategy's own test" do
    stub_const("Arena::Classic::STARTS_ON", days.second)
    allow(Arena::SinceTheBookPage).to receive(:build)

    described_class.perform_now("ninety_ten")

    expect([Arena::Backtest.classics.count, Arena::Backtest.books.count]).to eq([1, 0])
    expect(Arena::SinceTheBookPage).not_to have_received(:build)
  end
end
