# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::RoundOpeningService do
  def stock_with_history(symbol, closes, start_date)
    asset = create(:stock, symbol: symbol)
    closes.each_with_index do |close, i|
      create(:stock_value, asset: asset, date: start_date + i.days, base_price: close)
    end
    asset
  end

  let(:today) { Date.current }

  before { 3.times { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], today - 5) } }

  it "opens an open round dated on the given day and allocates the basket" do
    agent = create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 2 })

    round = described_class.call(agent: agent, on: today)

    expect(round).to have_attributes(status: "open", started_on: today)
    expect(round.positions.status_open.count).to eq(2)
  end

  it "opens an open-ended round for a continuous agent" do
    agent = create(:arena_agent, :private_agent, strategy_key: "momentum_5d", config: { "top_n" => 2 })

    round = described_class.call(agent: agent, on: today)

    expect(round.ends_on).to be_nil
    expect(round.horizon).to eq("continuous")
  end

  it "opens none for a paused agent", :aggregate_failures do
    agent = create(:arena_agent, strategy_key: "momentum_5d", paused_at: Time.current)

    expect(described_class.call(agent: agent, on: today)).to be_nil
    expect(agent.rounds).to be_empty
  end
end
