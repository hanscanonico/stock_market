# frozen_string_literal: true

require "rails_helper"

RSpec.describe "What search engines show of an instrument" do
  def content(name) = response.parsed_body.at_css(%(meta[name="#{name}"], meta[property="#{name}"]))["content"]

  before do
    stock = create(:stock, symbol: "AIR.PA", name: "Airbus SE", currency: "EUR")
    seed_asset_values(stock, [Date.new(2019, 5, 6), Date.new(2024, 5, 6)]) { { close: 100 } }
    stock.refresh_price_cache!
    create(:asset_description, asset: stock, locale: "en", body: "Airbus builds planes.")
  end

  it "names the price of today and the first year of the history, whatever the text about the company", :aggregate_failures do
    get "/instruments/AIR.PA"

    expect(response.parsed_body.title).to eq("Airbus SE (AIR.PA) Stock Price Today and Chart | VantageLedger")
    expect(content("description")).to start_with("Airbus SE stock price today").and include("since 2019")
    expect(content("og:description")).to eq(content("description"))
  end

  it "does so in French at the French address", :aggregate_failures do
    get "/fr/instruments/AIR.PA"

    expect(response.parsed_body.title).to match(/\AAction Airbus SE \(AIR\.PA\).: cours du jour \| VantageLedger\z/)
    expect(content("description")).to start_with("Le cours de l'action Airbus SE aujourd'hui").and include("depuis 2019")
  end
end
