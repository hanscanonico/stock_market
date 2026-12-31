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

  describe "in a table" do
    include ActiveSupport::Testing::TimeHelpers

    before { travel_to Time.zone.local(2026, 12, 25, 12) }

    def closes(symbol, days)
      asset = Asset.find_by(symbol: symbol)
      seed_asset_values(asset, days.keys) { |date, _| { close: days[date] } }
      asset.update!(current_price: days.values.last, current_price_date: days.keys.last)
    end

    def rows = all("tbody tr").map { |row| row.text(normalize_ws: true) }

    it "show their closeness, their year and their last session, with its day where it isn't that of the others", :aggregate_failures do
      gspc = create(:index, symbol: "^GSPC", name: "S&P 500")
      peer(gspc, "^GDAXI", "DAX", 0.53, type: :index)
      peer(gspc, "^NEW", "New Index", 0.6, type: :index, since: Date.new(2026, 6, 1))
      peer(gspc, "^DJI", "Dow Jones", 0.86, type: :index)
      closes("^GDAXI", Date.new(2025, 12, 23) => 100, Date.new(2026, 12, 22) => 200, Date.new(2026, 12, 23) => 190)
      closes("^NEW", Date.new(2026, 12, 23) => 10, Date.new(2026, 12, 24) => 11)
      closes("^DJI", Date.new(2025, 12, 23) => 40, Date.new(2026, 12, 23) => 50, Date.new(2026, 12, 24) => 52)

      visit "/instruments/%5EGSPC"
      within("section", text: "What moves the same way") do
        expect(all("thead th").map { |th| th.text(normalize_ws: true) }).to eq(["Name", "Correlation", "1 year", "Last session Close Dec 24"])
        expect(rows).to eq(["Dow Jones ^DJI 0.86 +30.00% ▲ +4.00%",
                            "New Index ^NEW 0.60 — ▲ +10.00%",
                            "DAX ^GDAXI 0.53 +90.00% ▼ -5.00% Close Dec 23"])
      end
    end

    it "count the changes of a rate in points" do
      peer(create(:interest_rate, symbol: "^TNX", name: "10-Year"), "^FVX", "5-Year", 0.9, type: :interest_rate)
      closes("^FVX", Date.new(2025, 12, 23) => 4.0, Date.new(2026, 12, 23) => 4.2, Date.new(2026, 12, 24) => 4.25)

      visit "/instruments/%5ETNX"
      expect(page).to have_css(".asset-related tbody tr", text: "+0.25 pt").and(have_css(".asset-table-change", text: "+0.05 pt"))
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
