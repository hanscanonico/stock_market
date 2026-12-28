# frozen_string_literal: true

require "rails_helper"

RSpec.describe Screeners::ReadyScreenPage do
  let(:screen) { Screeners::ReadyScreen.find("oversold-stocks") }

  def page_with(count, **)
    found = create_list(:stock, count).map do |stock|
      Screeners::ReadyScreensService::Match.new(symbol: stock.symbol, name: stock.name, value: 25.0)
    end
    result = Screeners::ReadyScreensService::Result.new(session_date: Date.new(2026, 12, 18),
                                                        matches: { "oversold-stocks" => found })
    described_class.build(screen: screen, result: result, **)
  end

  it "keeps every match without a limit" do
    expect(page_with(6)).to have_attributes(total: 6, cut_short?: false, matches: have_attributes(size: 6))
  end

  it "keeps the total of a list it cuts" do
    expect(page_with(6, limit: 5)).to have_attributes(total: 6, cut_short?: true, matches: have_attributes(size: 5))
  end

  it "is whole at exactly the limit" do
    expect(page_with(5, limit: 5)).to have_attributes(total: 5, cut_short?: false)
  end

  it "follows the market, unless asked for the closes behind the matches" do
    expect([page_with(1), page_with(1, live: false)].map { it.list.symbols.size }).to eq([1, 0])
  end

  it "leads to the other screens" do
    expect(page_with(0).other_screens.map(&:slug)).to eq(%w[overbought-stocks])
  end
end
