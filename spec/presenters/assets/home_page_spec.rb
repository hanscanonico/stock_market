# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::HomePage do
  subject(:home) { described_class.build }

  def matching(oversold: 0, overbought: 0)
    matches = { "oversold-stocks" => oversold, "overbought-stocks" => overbought }.transform_values do |count|
      Array.new(count) do
        stock = create(:stock)
        Screeners::ReadyScreensService::Match.new(symbol: stock.symbol, name: stock.name, value: 50.0)
      end
    end
    result = Screeners::ReadyScreensService::Result.new(session_date: Date.new(2026, 12, 18), matches: matches, near: {})
    allow(Screeners::ReadyScreensService).to receive(:call).and_return(result)
  end

  it "takes the first screen with a few matches, and shows five of them", :aggregate_failures do
    matching(oversold: 6, overbought: 9)

    expect(home.screen).to have_attributes(key: :oversold, total: 6)
    expect(home.screen.rows.size).to eq(5)
  end

  it "takes the other one if the first has too few", :aggregate_failures do
    matching(oversold: 2, overbought: 3)
    expect(home.screen).to have_attributes(key: :overbought, total: 3)

    matching(oversold: 2, overbought: 2)
    expect(described_class.build.screen).to have_attributes(key: :oversold, total: 2)

    matching(overbought: 1)
    expect(described_class.build.screen).to have_attributes(key: :overbought, total: 1)
  end

  it "has nothing to answer with before the first prices", :aggregate_failures do
    expect(home).to have_attributes(idea: nil, plan: nil, screen: nil, alert_example: nil)
    expect(home.claude).not_to be_finished
  end
end
