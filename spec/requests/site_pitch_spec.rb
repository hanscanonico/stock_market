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

  before { create(:stock, symbol: "AAPL", name: "Apple", asset_values_count: 2) }

  it "tells a visitor who came for a price, a guide, a statistic or a tool", :aggregate_failures do
    %w[/instruments/AAPL /instruments /articles/rsi-indicator /returns-by-weekday /movers /screeners /investment_simulations].each do |path|
      expect(pitch_on(path)).to be_present, path
    end
  end

  it "makes the promise of the home page, in the page's language", :aggregate_failures do
    pitch_on "/articles"
    expect(words).to start_with("Test an investing idea before you put money on it")
    expect(words).to include("Create a free account Free: 10 tests a day, 1 alert and 1 saved screen. No card.")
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
end
