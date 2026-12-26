# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Most volatile stocks" do
  let(:session) { Date.new(2026, 12, 18) }

  before { driven_by(:rack_test) }

  # Each close is the swing above 100 every other day, so a larger swing is a more volatile stock.
  def asset_with(type, symbol, swing, **)
    create(type, symbol: symbol, **).tap do |asset|
      seed_asset_values(asset, (0..260).map { |age| session - age }) do |_date, i|
        close = i.even? ? 100 : 100 + swing
        { open: close, close: close }
      end
    end
  end

  def table_rows(section) = all("##{section} tbody tr").map { |row| row.text.squish }

  context "with prices" do
    before do
      asset_with(:index, "^GSPC", 1, name: "S&P 500")
      asset_with(:index, "^FCHI", 2, name: "CAC 40", currency: "EUR")
      12.times { |i| asset_with(:stock, format("US%02d", i), 1 + i, name: "Stock #{i}", currency: "USD") }
      asset_with(:stock, "OR.PA", 6, name: "L'Oréal S.A.", currency: "EUR")
      asset_with(:stock, "AI.PA", 3, name: "Air Liquide S.A.", currency: "EUR")
    end

    it "ranks the ten steadiest and the ten most volatile US stocks beside their index", :aggregate_failures do
      visit "/support"
      within("footer") { click_link "Most volatile stocks" }

      expect(page).to have_css("h1", text: "The most volatile stocks, and the steadiest")
      expect(page).to have_text("12 stocks compared over the year to the close of Dec 18, 2026. " \
                                "The S&P 500: volatility 15.8%, largest fall −1.0%.")
      expect(find_by_id("cac40")).to have_text("The index itself: volatility 31.5%, largest fall −2.0%.")
      expect(table_rows("us").first).to eq("US00 Stock 0 15.8% −1.0%")
      expect(table_rows("us").map { |row| row[/\AUS\d+ Stock (\d+)/, 1].to_i }).to eq([*0..9, *11.downto(2)])
    end

    it "lists the whole CAC 40 the steadiest first, before the US stocks in French", :aggregate_failures do
      visit "/fr/most-volatile-stocks"

      expect(all("section h2").map(&:text)).to eq(["Le CAC 40, de la plus stable à la plus volatile", "Actions américaines", "Voir aussi"])
      expect(table_rows("cac40")).to match([/\AAir Liquide S\.A\. AI\.PA 47,0.% −2,9.%\z/, /\AL'Oréal S\.A\. OR\.PA /])
      expect(page).to have_link("Air Liquide S.A.", href: "/fr/instruments/AI.PA")
      expect(find_by_id("cac40")).to have_text("Il manque 38 membres, faute d'un an de cours jusqu'à cette date.")
      expect(find_by_id("us")).to have_no_text("Il manque")
    end
  end

  it "says so while there are no prices" do
    visit "/most-volatile-stocks"

    expect(page).to have_text(I18n.t("movers.no_prices"))
  end
end
