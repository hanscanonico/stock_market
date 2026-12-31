# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Instruments that move like another" do
  let(:jpm) { create(:stock, symbol: "JPM", name: "JPMorgan Chase & Co.") }

  before do
    driven_by(:rack_test)
    create(:stock, symbol: "KC", name: "Kingsoft Cloud")
  end

  def peer(asset, symbol, name, correlation, type: :stock, since: 1.year.ago.to_date)
    AssetPeer.create!(asset: asset, peer: create(type, symbol: symbol, name: name), correlation: correlation, since: since)
  end

  it "are listed closest first, with how close they are, in place of the neighbours in the alphabet", :aggregate_failures do
    peer(jpm, "WFC", "Wells Fargo & Company", 0.762, since: 1.year.ago.to_date + 1.week)
    peer(jpm, "BAC", "Bank of America Corporation", 0.794)

    visit "/instruments/JPM"
    within("section", text: "What moves like JPM") do
      expect(all("a").pluck(:href)).to eq(%w[/instruments/BAC /instruments/WFC])
      expect(page).to have_text("these had the daily changes closest to those of JPM over the past year: a correlation of 0.76 to 0.79, where 1 means always in step")
    end
    expect(page).to have_no_text("See also").and(have_no_text("Kingsoft Cloud"))
  end

  it "show their closeness, their year and their last session", :aggregate_failures do
    peer(jpm, "BAC", "Bank of America Corporation", 0.794)
    bac = Asset.find_by(symbol: "BAC")
    days = [1.year.ago.to_date - 1, 1.day.ago.to_date, Date.current]
    seed_asset_values(bac, days) { |_, i| { close: [40, 50, 52][i] } }
    bac.update!(current_price: 52, current_price_date: days.last)

    visit "/instruments/JPM"
    within("section", text: "What moves like JPM") do
      expect(all("thead th").map(&:text)).to eq(["Name", "Correlation", "1 year", "Last session"])
      expect(page).to have_css("tbody th a", text: "BAC").and(have_css(".peer-likeness", exact_text: "0.79"))
      expect(page).to have_css("[style='--likeness: 0.79']").and(have_css(".asset-table-year", text: "+30.00%"))
      expect(page).to have_css(".asset-table-change", text: "+4.00%")
    end
  end

  it "are said in French, and as the only one if there is one", :aggregate_failures do
    peer(create(:commodity, symbol: "GC=F", name: "Gold"), "SI=F", "Silver", 0.831, type: :commodity)

    visit "/fr/instruments/GC=F"
    within("section", text: "Ce qui évolue de la même façon") do
      expect(page).to have_link("Argent", href: "/fr/instruments/SI=F")
      expect(page).to have_text(/c'est le seul instrument du même type dont les variations quotidiennes ont été proches de celles de celui-ci.: une corrélation de 0,83, où 1/)
    end
  end

  it "say so if one of them was listed during the year", :aggregate_failures do
    peer(jpm, "BAC", "Bank of America Corporation", 0.794)
    peer(jpm, "NEWB", "New Bank", 0.6, since: 1.year.ago.to_date + 8.days)

    visit "/instruments/JPM"
    expect(page).to have_text("closest to those of JPM over the past year, or since the younger of the two was listed: a correlation of 0.60 to 0.79")
    visit "/fr/instruments/JPM"
    expect(page).to have_css("h2", exact_text: "Ce qui évolue comme JPM").and(have_text("les plus proches de celles de JPM"))
    expect(page).to have_text("Sur un an, ou depuis la cotation du plus récent des deux, ce sont les instruments du même type")
  end

  it "don't need the name of an instrument without a ticker" do
    peer(create(:index, symbol: "^GSPC", name: "S&P 500"), "^DJI", "Dow Jones", 0.86, type: :index)

    visit "/instruments/%5EGSPC"
    expect(page).to have_css("h2", exact_text: "What moves the same way").and(have_text("it alone had daily changes close to those of this one over the past year: a"))
  end

  it "are those of a company called by its name where few know its ticker", :aggregate_failures do
    peer(create(:stock, symbol: "MC.PA", name: "LVMH"), "RMS.PA", "Hermès International", 0.81)

    visit "/instruments/MC.PA"
    expect(page).to have_css("h2", exact_text: "What moves like LVMH").and(have_text("daily changes close to those of LVMH over"))
  end

  it "leave the page its related instruments if there are none" do
    visit instrument_path(jpm.symbol)

    expect(page).to have_css("h2", text: "See also").and(have_link("Kingsoft Cloud")).and(have_no_text("What moves like"))
  end
end
