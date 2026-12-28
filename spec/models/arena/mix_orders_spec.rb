# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::MixOrders do
  def orders(worth, cash, targets) = described_class.new(worth: worth.transform_values(&:to_d), cash: cash.to_d, targets: targets.transform_values(&:to_d))

  it "spends the cash on the parts of a new mix, and keeps the rest", :aggregate_failures do
    first = orders({}, 100_000, { stocks: "0.6", bonds: "0.3" })

    expect(first.sales).to be_empty
    expect(first.purchases(cash: 100_000.to_d)).to eq(stocks: 60_000, bonds: 30_000)
  end

  it "sells what grew over its part, and shares what that brought in between the others", :aggregate_failures do
    drifted = orders({ stocks: 80_000, bonds: 15_000, gold: 5_000 }, 0, { stocks: "0.5", bonds: "0.3", gold: "0.2" })

    expect(drifted.sales).to eq(stocks: 0.375)
    expect(drifted.purchases(cash: 29_970.to_d)).to eq(bonds: 14_985, gold: 14_985)
  end

  it "tops a mix up from what is over in cash, down to the cash it should keep" do
    expect(orders({ stocks: 50_000 }, 50_000, { stocks: "0.6" }).purchases(cash: 50_000.to_d)).to eq(stocks: 10_000)
  end

  it "sells the whole of what has no part any more" do
    expect(orders({ stocks: 60_000, bonds: 40_000 }, 0, { stocks: "0.6" }).sales).to eq(bonds: 1)
  end

  it "spends no more than there is, to the cent" do
    thirds = orders({}, "100.01", { a: "0.33", b: "0.33", c: "0.34" })

    expect(thirds.purchases(cash: "100.01".to_d).values.sum).to be_between(99.98, 100.01)
  end

  it "leaves gaps under a dollar alone", :aggregate_failures do
    close = orders({ stocks: "60000.99", bonds: "39999.01" }, 0, { stocks: "0.6", bonds: "0.4" })

    expect(close.sales).to be_empty
    expect(close.purchases(cash: 0.to_d)).to be_empty
    expect(orders({ stocks: 60_001, bonds: 39_999 }, 0, { stocks: "0.6", bonds: "0.4" }).sales).to have_key(:stocks)
  end

  it "makes no order under a dollar for a part that the cash can't top up" do
    short = orders({ stocks: "49998.90", bonds: "25000.60", gold: "25000.50" }, 0, { stocks: "0.5", bonds: "0.25", gold: "0.25" })

    expect(short.purchases(cash: "0.90".to_d)).to be_empty
  end
end
