# frozen_string_literal: true

require "rails_helper"

RSpec.describe SharePictures::ComparisonPicture do
  include ActiveSupport::Testing::TimeHelpers

  before do
    travel_to(Date.new(2026, 12, 22))
    seed_closes(create(:stock, symbol: "NVDA", name: "NVIDIA Corporation"), from: Date.new(2021, 1, 4), to: Date.new(2026, 12, 21))
    seed_closes(create(:stock, symbol: "AMD", name: "Advanced Micro Devices"), from: Date.new(2021, 1, 4), to: Date.new(2026, 12, 21),
                                                                               step: -0.01)
  end

  it "has one address per pair" do
    expect(%w[nvda-vs-amd amd-vs-nvda NVDA-vs-AMD nvda-vs-nope].map { |slug| described_class.find(slug: slug)&.subject })
      .to eq(["nvda-vs-amd", nil, nil, nil])
  end

  it "draws both lines of the page's chart from the same close, each with its change", :aggregate_failures do
    card = described_class.find(slug: "nvda-vs-amd").card(ApplicationController.helpers)
    chart = Comparisons::FiguresService.call(assets: Asset.where(symbol: %w[NVDA AMD]).in_order_of(:symbol, %w[NVDA AMD])).chart_data

    expect(card.title).to eq("NVDA vs AMD")
    expect(card.chart.lines.map { |line| line.points.map(&:last) }).to eq(chart[:datasets].map { |set| set[:data].map(&:to_f) })
    expect(card.chart.baseline).to eq(0)
    expect(card.figures.map(&:label)).to eq(["NVIDIA Corporation", "Advanced Micro Devices"])
    expect(card.figures.map(&:tone)).to eq(%w[positive negative])
    expect(card.dates).to eq("Closes from #{card.chart.from} to Dec 21, 2026")
  end
end
