# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceAlertExamplesHelper do
  def title(symbol)
    start = PriceAlerts::Example::Bar.new(date: Date.new(2026, 9, 25), low: 1, high: 1, close: 1)
    helper.price_alert_example_title(instance_double(PriceAlerts::Example, asset: build_stubbed(:stock, symbol: symbol), start: start))
  end

  it "names the shares that everyone knows, and gives the symbol of the others", :aggregate_failures do
    expect(title("TSLA")).to eq("An alert on Tesla, set on September 25")
    expect(title("SPCX")).to eq("An alert on SPCX, set on September 25")
  end
end
