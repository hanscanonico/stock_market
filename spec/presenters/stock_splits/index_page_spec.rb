# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockSplits::IndexPage do
  subject(:page) { described_class.build }

  let(:event) { Assets::StockSplitsService::Event.new(symbol: "NVDA", name: "NVIDIA", date: Date.new(2025, 6, 10), split: nil, change_percent: 1) }

  before do
    result = Assets::StockSplitsService::Result.new(session_date: Date.new(2027, 1, 4), events: [event])
    allow(Assets::StockSplitsService).to receive(:call).and_return(result)
  end

  it "keeps the years without a split, newest first" do
    expect(page.events_by_year.to_a).to eq([[2027, []], [2026, []], [2025, [event]]])
  end

  it "writes a ratio as investors do, in both languages", :aggregate_failures do
    splits = %w[10 1.5 0.125].map { |ratio| Assets::StockSplit.from_ratio(BigDecimal(ratio)) }

    expect(splits.map { |split| page.ratio(split) }).to eq(%w[10-for-1 3-for-2 1-for-8])
    expect(I18n.with_locale(:fr) { splits.map { |split| page.ratio(split) } })
      .to eq(["10 pour 1", "3 pour 2", "1 pour 8"])
    expect(splits.map { |split| page.reverse_note(split) }).to eq([nil, nil, "(reverse)"])
  end
end
