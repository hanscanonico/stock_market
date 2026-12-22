# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Stance do
  it "reads the last trade of each run" do
    held = create(:arena_backtest, :example, example_symbol: "SPY", sides: { "2025-03-05" => "buy" })
    sold = create(:arena_backtest, :example, example_symbol: "QQQ", sides: { "2025-03-05" => "buy", "2025-03-20" => "sell" })

    expect(described_class.of([held, sold])).to eq(
      held.id => described_class.new(held: true, since: Date.new(2025, 3, 5)),
      sold.id => described_class.new(held: false, since: Date.new(2025, 3, 20))
    )
  end

  it "waits in cash before the first trade" do
    expect(described_class.after(nil)).to eq(described_class.new(held: false, since: nil))
  end
end
