# frozen_string_literal: true

require "rails_helper"

RSpec.describe "What the site is for, at the end of a page" do
  def pitch = response.parsed_body.at_css(".site-pitch")
  def words = pitch.text.tr("\u00a0\u202f", " ").squish

  def pitch_on(path)
    get path
    expect(response).to have_http_status(:ok), path
    pitch
  end

  let!(:share) { create(:stock, symbol: "AAPL", name: "Apple", asset_values_count: 2) }

  it "tells a visitor who came for a price, a guide, a statistic or a tool", :aggregate_failures do
    %w[/instruments/AAPL /instruments /articles/rsi-indicator /returns-by-weekday /movers /screeners /investment_simulations].each do |path|
      expect(pitch_on(path)).to be_present, path
    end
  end

  it "makes the promise of the home page, in the page's language", :aggregate_failures do
    pitch_on "/articles"
    expect(words).to start_with("Test an investing idea before you put money on it")
    expect(words).to include("Create a free account Free: 10 tests a day, 1 alert and 1 saved search. No card.")
    expect(pitch.css("li a").pluck("href")).to eq(["/alpha-arena/backtests/new", "/screeners", "/stock-alerts"])

    pitch_on "/fr/articles"
    expect(words).to start_with("Testez vos idées d'investissement avant d'y mettre votre argent")
    expect(pitch.css("li a").pluck("href")).to eq(["/fr/alpha-arena/backtests/new", "/fr/screeners", "/fr/stock-alerts"])
  end

  it "stays away from the pages that say it themselves, help, sell or sign in", :aggregate_failures do
    %w[/alpha-arena /alpha-arena/examples /stock-alerts /pricing /support /about /users/sign_up /users/sign_in].each do |path|
      expect(pitch_on(path)).to be_nil, path
    end
  end

  it "gives way to the closing words of the home page, which has said it all", :aggregate_failures do
    %w[/ /fr].each do |path|
      expect(pitch_on(path)).to be_present, path
      expect(response.parsed_body.at_css("#site-pitch-title")).to be_nil, path
    end
  end

  it "is not for a member" do
    sign_in create(:user)

    expect(pitch_on("/instruments/AAPL")).to be_nil
  end

  context "with three months of prices on the page of a share" do
    let(:share) { create(:stock, symbol: "AAPL", name: "Apple", current_price_date: Date.current) }

    before do
      dates = [400, *(1..PriceAlerts::Example::SESSIONS)].map { |days| days.days.ago.to_date }
      seed_asset_values(share, dates) { |_, i| { close: 100 + i, high: 101 + i } }
    end

    def alert_links = response.parsed_body.css(".asset-detail a").select { it.text.match?(/alert|email/i) }.pluck("href")

    it "is an alert on that share, which the links to one lead to", :aggregate_failures do
      expect(pitch_on("/instruments/AAPL")["id"]).to eq("price-alert")
      expect(words).to start_with("Get an email when Apple reaches your price")
      expect(alert_links).to eq(["#price-alert"] * 2)
    end

    it "leaves a member the form alone", :aggregate_failures do
      sign_in create(:user)

      expect(pitch_on("/instruments/AAPL")).to be_nil
      expect(alert_links).to eq([new_price_alert_path(asset_id: share.id)])
    end

    it "says nothing of a price that is no longer followed", :aggregate_failures do
      share.update!(current_price_date: 2.months.ago)

      expect(pitch_on("/instruments/AAPL")["id"]).to be_nil
      expect(alert_links).to eq([new_price_alert_path(asset_id: share.id)])
    end
  end
end
