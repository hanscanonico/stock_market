# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::GroupSession do
  def stock(symbol, date) = create(:stock, symbol: symbol, current_price: 10, current_price_date: date)

  it "stops at the newest session that all its stocks have closed, without those that stopped trading", :aggregate_failures do
    stock("AAA", Date.new(2026, 12, 18))
    stock("BBB", Date.new(2026, 12, 17))
    stock("OLD", Date.new(2026, 12, 12))
    stock("OTHER", Date.new(2026, 12, 16))
    session = described_class.new(%w[AAA BBB OLD UNKNOWN])

    expect(session.date).to eq(Date.new(2026, 12, 17))
    expect(session.stocks.map(&:symbol)).to contain_exactly("AAA", "BBB")
  end

  it "finishes a month once all its stocks have closed the last weekday", :aggregate_failures do
    stock("AAA", Date.new(2026, 11, 30))
    late = stock("BBB", Date.new(2026, 11, 27))
    expect(described_class.new(%w[AAA BBB]).finished_months(since: Date.new(2026, 9, 1))).to eq([Date.new(2026, 9, 1), Date.new(2026, 10, 1)])

    late.update!(current_price_date: Date.new(2026, 11, 30))
    expect(described_class.new(%w[AAA BBB]).last_finished_month).to eq(Date.new(2026, 11, 1))
  end

  it "has no finished month without prices" do
    expect(described_class.new(%w[AAA]).finished_months(since: Date.new(2026, 1, 1))).to eq([])
  end

  it "has no date without prices" do
    expect(described_class.new(%w[AAA]).date).to be_nil
  end
end
