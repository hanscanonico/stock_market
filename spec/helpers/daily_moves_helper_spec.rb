# frozen_string_literal: true

require "rails_helper"

RSpec.describe DailyMovesHelper do
  helper ArticlesHelper

  it "names the decades under the chart" do
    chart = Charts::Counts.new({ 2019 => [1, 0], 2020 => [9, 12] })
    index = instance_double(DailyMoves::IndexPage::Index, name: "S&P 500", chart: chart)

    expect(helper.daily_moves_chart_words(index)[:short_names]).to eq([nil, 2020])
  end
end
