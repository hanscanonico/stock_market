# frozen_string_literal: true

require "rails_helper"

RSpec.describe RecordHighsHelper do
  helper ArticlesHelper

  def outcome(rise_share) = ChangeSummary.new(total: 10, rise_share: rise_share, average: 1.0)

  def index(five_years_known: true)
    horizons = { 12 => [71.4, 69.6], 60 => [39.0, 72.2] }.transform_values do |record, any_day|
      Assets::RecordHighsService::Horizon.new(after_record: outcome(record), after_any_day: outcome(any_day))
    end
    instance_double(RecordHighs::IndexPage::Index, name: "S&P 500", horizons: horizons, five_years_known?: five_years_known)
  end

  it "answers in a sentence, one and five years after a record" do
    expect(helper.record_answer_text(index))
      .to eq("One year after a record, the S&P 500 was higher in 71% of cases, against 70% after any day. " \
             "Five years after, in 39%, against 72%.")
  end

  it "says nothing before five years after a record are known" do
    expect(helper.record_answer_text(index(five_years_known: false))).to be_nil
  end

  it "names the year with the most records, and the decades under the chart", :aggregate_failures do
    chart = Charts::Counts.new({ 1999 => [1], 2000 => [0], 2001 => [2] })
    words = helper.record_highs_chart_words(instance_double(RecordHighs::IndexPage::Index, name: "S&P 500", chart: chart, most_records: [2001, 2]))

    expect(words[:label]).to end_with("Most: 2, in 2001.")
    expect(words[:short_names]).to eq([nil, 2000, nil])
  end
end
