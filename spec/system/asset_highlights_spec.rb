# frozen_string_literal: true

require "rails_helper"

RSpec.describe "What a visitor learns under the price of an asset" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test)
    travel_to Time.zone.local(2026, 12, 23, 12)
    seed_asset_values(stock, [Date.new(2016, 12, 20), Date.new(2025, 12, 19), Date.new(2026, 12, 22)]) do |_, i|
      { close: [10.0, 20.0, 42.0][i] }
    end
    stock.update!(current_price: 42, current_price_date: Date.new(2026, 12, 22))
  end

  let(:stock) { create(:stock, symbol: "KO", name: "Coca-Cola") }

  def test_every_strategy
    Arena::StockResult.strategies.each_with_index do |key, i|
      create(:arena_stock_result, example_key: key, final_value: i.zero? ? 250_000 : 150_000)
    end
  end

  def facts = all(".asset-highlight").map { |fact| fact.text(normalize_ws: true) }

  it "leads to the strategies tested on it, to what an amount became and to an alert", :aggregate_failures do
    test_every_strategy
    visit "/instruments/KO"

    expect(facts).to eq(["#{Arena::StockResult.strategies.size} trading strategies, tested on it since 2016 1 beat simply holding it",
                         "$10,000 invested 10 years ago About $42,000 today",
                         "Waiting for a price? One email when it gets there"])
    expect(page).to have_link("1 beat simply holding it", href: "#asset-strategy-tests-title")
    expect(page).to have_css("h2#asset-strategy-tests-title")

    click_link "One email when it gets there"
    expect(page).to have_css("h1", text: "Create a free account")
  end

  it "opens the simulation on the same amount and day" do
    visit "/instruments/KO"
    click_link "About $42,000 today"

    expect(page).to have_text("$42,000").and have_field("amount", with: "10000").and have_field("start_date", with: "2016-12-20")
  end

  it "speaks French, and says only what it knows" do
    visit "/fr/instruments/KO"

    expect(facts).to eq(["10 000 $ investis il y a 10 ans Environ 42 000 $ aujourd'hui",
                         "Vous attendez un prix ? Un e-mail dès que le cours l'atteint"])
  end

  it "leaves out an asset of which it knows neither" do
    pair = create(:foreign_exchange, symbol: "EURUSD=X", current_price: 1.1, current_price_date: Date.new(2026, 12, 22))
    seed_asset_values(pair, [Date.new(2016, 12, 20), Date.new(2026, 12, 22)])
    visit "/instruments/EURUSD=X"

    expect(page).to have_no_css(".asset-highlights")
  end

  it "leaves the page of a member to the prices" do
    login_as(create(:user), scope: :user)
    visit "/instruments/KO"

    expect(page).to have_no_css(".asset-highlights")
  end

  it "says nothing of today without a recent price" do
    stock.update!(current_price_date: Date.new(2026, 11, 2))
    visit "/instruments/KO"

    expect(page).to have_no_css(".asset-highlights")
  end

  { "FNMA" => "in public hands", "AES" => "bought for cash" }.each do |symbol, fate|
    it "says nothing of a company #{fate}, whose page tells what happened", :aggregate_failures do
      stock.update!(symbol: symbol)
      visit "/instruments/#{symbol}"

      expect(page).to have_css(".asset-fate")
      expect(page).to have_no_css(".asset-highlights")
    end
  end
end
