# frozen_string_literal: true

require "rails_helper"

RSpec.describe Presidents::IndexPage do
  include ActiveSupport::Testing::TimeHelpers

  # Presidents at the same day of their time in office, then one at +10% who leaves on January 20, 2029.
  def index(*same_days, days: 30)
    terms = [*same_days, 10].map.with_index do |change, i|
      Assets::PresidenciesService::Term.new(name: "President #{i}", from: Date.new(2025, 1, 20), to: Date.new(2029, 1, 20),
                                            change: change, yearly: nil, fall: 0, same_day: change)
    end
    result = Assets::PresidenciesService::Result.new(last_date: Date.new(2025, 2, 19), terms: terms, unfinished: terms.last, days: days)
    described_class::Index.new(scope: "presidents", key: :sp500, name: "S&P 500", symbol: "^GSPC", result: result)
  end

  before { travel_to(Date.new(2029, 1, 19)) }

  it "compares the current president with three others at least", :aggregate_failures do
    expect(index(5, 20, nil)).to have_attributes(compared: [5, 20], compared?: false, columns: %i[change yearly fall])
    expect(index(5, 20, 30)).to have_attributes(compared?: true, ahead: 2, columns: %i[change yearly fall same_day])
  end

  it "compares nobody in the first month" do
    expect(index(5, 20, 30, days: 29)).to have_attributes(compared?: false, current: have_attributes(name: "President 3"))
  end

  it "counts neither a tie as better nor an unchanged index as a rise" do
    expect(index(0, 10, 20)).to have_attributes(ahead: 1, rises: 2)
  end

  it "draws no president without a change per year, and nothing for a single one", :aggregate_failures do
    terms = [4.0, -2.0, nil].map.with_index do |yearly, i|
      index(5).result.terms.first.with(from: Date.new(2017 + (4 * i), 1, 20), yearly: yearly)
    end
    drawn = ->(some) { index(5).then { it.with(result: it.result.with(terms: some)) }.chart }

    expect(drawn.call(terms).values.values).to eq([4.0, -2.0])
    expect(drawn.call(terms.last(2))).to be_nil
  end

  it "has nobody in office from the day the term ends, even if the prices stop before", :aggregate_failures do
    travel_to(Date.new(2029, 1, 20))

    expect(index(5, 20, 30)).to have_attributes(current: nil, compared?: false)
    expect(index(5, 20, 30).completed.map(&:name)).to eq(["President 0", "President 1", "President 2"])
  end
end
