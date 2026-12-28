# frozen_string_literal: true

require "rails_helper"

RSpec.describe CalendarMonths::IndexPage do
  subject(:page) { described_class.build(locale: :en) }

  before do
    winters = (2010..2020).index_with { |year| year == 2010 ? 50.0 : 1.0 }
    { "^GSPC" => winters.except(2010), "^FCHI" => winters.except(2020) }.each_with_index do |(symbol, rallies), i|
      result = instance_double(Assets::CalendarMonthsService::Result, rallies: rallies, last_date: Date.new(2021, 2, 11 + i),
                                                                      last_month: Date.new(2021, 1, 1))
      allow(Assets::CalendarMonthsService).to receive(:call).with(symbol: symbol).and_return(result)
    end
  end

  it "sums up the winters on screen only, for an index that is a winter behind", :aggregate_failures do
    cac40 = page.indexes.last

    expect(page.rally_years).to eq(2020.downto(2011).to_a)
    expect(cac40.rally_in(2020)).to be_nil
    expect(cac40.rally_over(page.rally_years)).to have_attributes(total: 9, average: 1.0)
  end

  it "finds the best and the worst month among those with prices", :aggregate_failures do
    averages = { 1 => [], 2 => [3.0], 3 => [-2.0] }
    months = averages.transform_values { |changes| Assets::CalendarMonthsService::Row.new(all_years: ChangeSummary.of(changes), recent_years: nil) }
    index = described_class::Index.new(name: "S&P 500", symbol: "^GSPC", result: instance_double(Assets::CalendarMonthsService::Result, months: months))

    expect(index.best_month).to eq(2)
    expect(index.worst_month).to eq(3)
  end

  it "is dated by its newest close, not by its last finished month" do
    expect(page.last_date).to eq(Date.new(2021, 2, 12))
  end
end
