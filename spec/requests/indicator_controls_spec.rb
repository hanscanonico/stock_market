# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator controls", type: :request do
  let(:stock) { create(:stock, symbol: "AAPL") }

  before do
    seed_asset_values(stock, [2.days.ago.to_date, 1.day.ago.to_date]) { |_date, i| { close: 150.0 + i } }
    sign_in create(:user, :pro, confirmed_at: Time.current)
  end

  it "colours each period's dot with that period's line colour" do
    get indicator_instrument_path(stock.symbol, kind: :sma)

    dots = Nokogiri::HTML(response.body).css(".indicator-chip .indicator-color-dot").pluck("style")
    expect(dots).to eq([
      "--dot-color: rgb(255, 165, 0)",
      "--dot-color: rgb(153, 102, 255)",
      "--dot-color: rgb(255, 99, 132)",
      "--dot-color: rgb(54, 162, 235)"
    ])
  end
end
