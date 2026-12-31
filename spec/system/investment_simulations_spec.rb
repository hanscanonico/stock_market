# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Investment simulations" do
  include ActiveSupport::Testing::TimeHelpers

  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  before do
    driven_by(:rack_test)
    travel_to Time.utc(2026, 12, 23, 17)
  end

  # Three closes at 100 and one at 200, a month apart.
  def trade(asset)
    seed_asset_values(asset, Array.new(4) { |i| Date.new(2026, 9, 22) >> i }) { |_date, i| { close: i == 3 ? 200.0 : 100.0 } }
  end

  def simulate(asset, **params)
    visit investment_simulations_path(asset_symbol: asset.symbol, amount: 100, start_date: "2026-09-22", **params)
  end

  def table_rows
    all(".compare-table tbody tr").to_h { |row| [row.find("th").text, row.all("td").map(&:text)] }
  end

  def already_run(count)
    page.driver.browser.set_cookie("#{SimulationTracking::COOKIE_NAME}=#{CGI.escape(simulations_cookie(count))}")
  end

  describe "opening the page" do
    it "shows a worked example in a form ready to be changed", :aggregate_failures do
      trade(create(:etf, symbol: "SPY", name: "S&P 500 ETF"))
      visit investment_simulations_path

      expect(page).to have_css("h2", text: "$200 a month in the S&P 500 (SPY) since September 2026 would be worth $1,200 today.")
      expect(page).to have_text("+$600 (+100.0%) on $600 invested").and have_link("the S&P 500 (SPY)", href: instrument_path(symbol: "SPY"))
      expect(page).to have_text("Waiting each time for a price 10% below the highest so far would have left you with 50.0% less.")
      expect(page).to have_no_text("left today").and have_link("How dollar-cost averaging works", href: article_path("dollar-cost-averaging"))
      expect(page).to have_field("Amount", with: "200").and have_field("From", with: "2016-12-23")

      fill_in "Amount", with: 100
      click_button "Calculate"
      expect(page).to have_css("h2", text: "$100 a month in the S&P 500 (SPY) since September 2026 would be worth $600 today.")
      expect(page).to have_text("4 simulations left today.")
    end

    it "opens on a world fund, in euros, on the French page", :aggregate_failures do
      trade(create(:etf, symbol: "IWDA.AS", name: "iShares Core MSCI World UCITS ETF", currency: "EUR"))
      visit "/fr/investment_simulations"

      expect(page).to have_css("h2", normalize_ws: true, text: "Avec 200 € par mois sur le MSCI World (IWDA.AS) depuis septembre 2026, " \
                                                               "vous auriez 1 200 € aujourd'hui.")
      expect(page).to have_field("Montant", with: "200")
    end

    it "shows the form alone without prices for the example", :aggregate_failures do
      visit investment_simulations_path

      expect(page).to have_select("Asset", with_options: ["Choose an asset"]).and have_button("Calculate")
      expect(page).to have_no_css(".simulation-outcome").and have_no_css(".alert-error")
    end
  end

  describe "the result of one asset" do
    before { trade(apple) }

    it "is a sentence, then the figures behind it", :aggregate_failures do
      simulate(apple, end_date: "2026-12-22")

      expect(page).to have_css("h2", text: "$100 a month in Apple from September 2026 would have been worth $600 on December 22, 2026.")
      expect(page).to have_text("+$300 (+100.0%) on $300 invested")
      figures = all(".key-figure").to_h { |figure| [figure.find("dt").text, figure.find("dd").text] }
      expect(figures).to eq("Purchases" => "3", "Quantity held" => "3", "Average price paid" => "$100.00",
                            "Price on December 22, 2026" => "$200.00")
    end

    it "is written the French way on the French page", :aggregate_failures do
      simulate(apple, end_date: "2026-12-22", locale: :fr)

      expect(page).to have_css("h2", text: "600 $").and have_css("dd", text: "200,00 $", normalize_ws: true)
      expect(page).to have_text("+300 $ (+100,0 %)", normalize_ws: true)
    end

    it "buys nothing after today", :aggregate_failures do
      simulate(apple, end_date: "2030-12-31")

      expect(page).to have_css("h2", text: "would be worth").and have_text("on $400 invested")
      expect(page).to have_field("To", with: "2026-12-23")
    end

    it "buys every year for the next simulation too, and every month for a frequency nobody offers", :aggregate_failures do
      simulate(apple, frequency: "yearly")
      expect(page).to have_css("h2", text: "$100 a year in Apple").and have_text("on $100 invested")
      fill_in "Amount", with: 250
      click_button "Calculate"
      expect(page).to have_css("h2", text: "$250 a year in Apple")

      simulate(apple, frequency: "weekly")
      expect(page).to have_select("How often", selected: "Every month", options: ["Once", "Every month", "Every year"])
    end

    it "buys only once if asked to", :aggregate_failures do
      simulate(apple)
      select "Once", from: "How often"
      click_button "Calculate"

      expect(page).to have_css("h2", text: "$100 in Apple since September 22, 2026 would be worth $200 today.")
      expect(page).to have_text("+$100 (+100.0%) on $100 invested").and have_css("dt", text: "Price paid").and have_no_css("dt", text: "Purchases")
      expect(page).to have_select("How often", selected: "Once")
    end

    it "has no chart for a period without a trading day, which buys at the close before it", :aggregate_failures do
      simulate(apple, start_date: "2026-10-24", end_date: "2026-10-25")

      expect(page).to have_css("h2", text: "$100 a month in Apple from October 2026 would have been worth $100 on October 25, 2026.")
      expect(page).to have_no_css("canvas")
      simulate(apple, start_date: "2026-10-22", end_date: "2026-10-25")
      expect(page).to have_css("canvas")
    end

    it "gives a loss too small for the return to show, and a return of zero" do
      asset = create(:stock)
      seed_asset_values(asset, [Date.new(2026, 10, 1), Date.new(2026, 10, 20)]) { |_date, i| { close: [100.0, 99.996][i] } }
      simulate(asset, amount: 999, start_date: "2026-10-01", end_date: "2026-10-20")

      expect(page).to have_text("−$0.04 (0.0%) on $999 invested")
    end
  end

  describe "the comparison of two assets" do
    let(:other) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.", currency: "USD") }

    before { [apple, other].each { |asset| trade(asset) } }

    it "gives the better one first in the sentence, and both in the order asked for under it", :aggregate_failures do
      other.asset_values.find_by(date: Date.new(2026, 12, 22)).update!(close: 300)
      other.refresh_price_cache!
      simulate(apple, comparison_asset_symbol: "MSFT")

      expect(page).to have_css("h2", text: "$100 a month since September 2026 would have returned 150.0% in Microsoft and 75.0% in Apple.")
      expect(all(".compare-table thead th").map(&:text)).to eq(%w[Figure AAPL MSFT])
      expect(table_rows).to include("Invested" => ["$400", "$400"], "Worth today" => ["$700", "$1,000"],
                                    "Gain or loss" => ["+$300", "+$600"])
    end

    it "warns of two currencies, in the language of the page", :aggregate_failures do
      other.update!(currency: "EUR")
      simulate(apple, comparison_asset_symbol: "MSFT")
      expect(page).to have_css("h2", text: "$100 or €100 a month").and have_text("These two results are in different currencies.")

      simulate(apple, comparison_asset_symbol: "MSFT", locale: :fr)
      expect(page).to have_text("Chaque rendement est dans la devise de l'actif, sans les variations de change.")
    end

    it "says how to compare if the second one is the first again, or unknown", :aggregate_failures do
      %w[AAPL NOPE].each do |symbol|
        simulate(apple, comparison_asset_symbol: symbol)
        expect(page).to have_css("h2", text: "$100 a month in Apple")
        expect(page).to have_css(".alert-info", text: "To compare, choose a second asset from the list, different from the first.")
      end
      simulate(apple, comparison_asset_symbol: "")
      expect(page).to have_no_css(".alert-info")
    end

    it "says that the second one has no price in the period, beside the result of the first", :aggregate_failures do
      other.asset_values.delete_all
      simulate(apple, comparison_asset_symbol: "MSFT")

      expect(page).to have_css("h2", text: "$100 a month in Apple")
      expect(page).to have_css(".alert-info", text: "We have no prices of Microsoft in this period, so there's nothing to compare with.")
    end
  end

  describe "after inflation" do
    let(:other) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.", currency: "EUR") }
    let(:source) { "Inflation: the US consumer price index (CPI-U, all items) of the Bureau of Labor Statistics, read on December 18, 2026." }

    before do
      trade(apple)
      travel_to(Time.zone.local(2026, 12, 18, 14)) { store_us_prices(Date.new(2026, 9), [100.0, 125.0, 125.0]) }
    end

    it "counts each amount in the dollars of the month it ends in, under the result as quoted", :aggregate_failures do
      simulate(apple, end_date: "2026-11-25")

      expect(page).to have_text("$0 (0.0%) on $300 invested")
      expect(find_by_id("simulation_outcome")).to have_text("In November 2026 dollars: $325 put in, $300 at the end, −7.7% after inflation.")
      expect(page).to have_css("#simulation_outcome .negative", text: "−7.7%")
      expect(page).to have_text("#{source} BLS.gov cannot vouch for the data or analyses derived from these data")
      expect(page).to have_no_text("not out yet")
    end

    it "counts in today's dollars past the last month published, with no inflation since, and says so", :aggregate_failures do
      simulate(apple)

      expect(page).to have_text("In today's dollars: $425 put in, $700 at the end, +64.7% after inflation.")
      expect(page).to have_text("Consumer prices after November 2026 aren't out yet, so the months since count as no inflation.")
    end

    it "is written the French way on the French page", :aggregate_failures do
      simulate(apple, end_date: "2026-11-25", locale: :fr)
      expect(page).to have_text("En dollars de novembre 2026 : 325 $ investis, 300 $ à la fin, soit −7,7 % après inflation.", normalize_ws: true)
      expect(page).to have_text("lu le 18 décembre 2026. Le BLS demande de citer cette phrase : « BLS.gov cannot vouch", normalize_ws: true)

      simulate(apple, locale: :fr)
      expect(page).to have_text("En dollars d'aujourd'hui : 425 $ investis, 700 $ à la fin, soit +64,7 % après inflation.", normalize_ws: true)
      expect(page).to have_text("Les prix à la consommation après novembre 2026 ne sont pas encore publiés : les mois suivants comptent sans inflation.",
                                normalize_ws: true)
    end

    it "gives none for an amount in euros, and says why", :aggregate_failures do
      trade(other)
      simulate(other)
      expect(page).to have_css(".simulation-outcome", text: "€700")
      expect(page).to have_no_text("put in").and have_no_text("BLS.gov")
      expect(page).to have_text("Only amounts in dollars have a figure after inflation: no consumer price index of another currency is stored yet.")

      simulate(apple, comparison_asset_symbol: "MSFT")
      expect(table_rows).to include("Worth today" => ["$700", "€700"], "Invested, in today's dollars" => ["$425", "—"],
                                    "Return after inflation" => ["+64.7%", "—"])
      expect(page).to have_text("Only amounts in dollars have a figure after inflation").and have_text(source)
    end

    it "names the month of its dollars in a comparison that ends in a published one" do
      trade(create(:stock, symbol: "MSFT", name: "Microsoft Corp.", currency: "USD"))
      simulate(apple, comparison_asset_symbol: "MSFT", end_date: "2026-11-25")

      expect(table_rows).to include("Invested, in November 2026 dollars" => ["$325", "$325"])
    end

    {
      "without consumer prices" => -> { ConsumerPrice.delete_all },
      "with a hole in them, as a first fill that stopped" => -> { ConsumerPrice.where(month: Date.new(2026, 10)).delete_all },
      "with none since July" => -> { ConsumerPrice.where(month: Date.new(2026, 8)..).delete_all && store_us_prices(Date.new(2026, 7), [99.0]) }
    }.each do |state, change|
      it "gives none #{state}", :aggregate_failures do
        instance_exec(&change)
        simulate(apple)

        expect(page).to have_css(".simulation-outcome").and have_no_text("after inflation")
        expect(page).to have_no_text("Return after inflation").and have_no_text("BLS.gov")
      end
    end
  end

  describe "what is wrong in the form" do
    before { trade(apple) }

    it "is said in place of the result", :aggregate_failures do
      { { amount: "0" } => "Enter an amount above zero, up to 1,000,000,000.",
        { amount: "1e400" } => "Enter an amount above zero",
        { start_date: "" } => "Enter a start date.",
        { end_date: "2026-09-01" } => "The start date must be before the end date.",
        { start_date: "2027-01-01" } => "The start date can't be in the future.",
        { asset_symbol: "NOPE" } => "Choose an asset from the list.",
        { start_date: "2020-01-01", end_date: "2020-06-01" } => "We have no prices for this asset in this period." }.each do |params, message|
        simulate(apple, **params)
        expect(page).to have_css(".alert-error", text: message).and have_no_css(".simulation-outcome")
      end
    end

    it "is said in French on the French page" do
      simulate(apple, start_date: "2027-01-01", locale: :fr)

      expect(page).to have_css(".alert-error", text: "La date de début ne peut pas être dans le futur.")
    end

    it "keeps the form as it was sent" do
      simulate(apple, amount: "0", frequency: "yearly")

      expect(page).to have_field("Amount", with: "0").and have_select("How often", selected: "Every year")
    end

    it "says why an asset can't be simulated, in the language of the page", :aggregate_failures do
      rate = create(:interest_rate, symbol: "^TNX", name: "US 10 Year Treasury")
      create(:index, symbol: "^VIX", name: "CBOE Volatility Index")

      simulate(rate)
      expect(page).to have_css(".alert-error", text: "^TNX is the yield of the US 10 Year Treasury: a rate, not a price")
      simulate(rate, locale: :fr)
      expect(page).to have_css(".alert-error", text: "^TNX (Taux américain à 10 ans) est un taux, pas un prix")
      visit investment_simulations_path(asset_symbol: "^VIX")
      expect(page).to have_css(".alert-error", text: "CBOE Volatility Index (^VIX) isn't a price anyone can buy at")
    end
  end

  it "says that an index leaves dividends out", :aggregate_failures do
    [create(:index, symbol: "^FCHI", name: "CAC 40 Index", currency: "EUR"), apple].each { |asset| trade(asset) }
    simulate(apple)
    expect(page).to have_css(".simulation-outcome").and have_no_text("dividends are left out")
    simulate(apple, comparison_asset_symbol: "^FCHI", locale: :fr)
    expect(page).to have_text("CAC 40 : les dividendes ne sont pas pris en compte")
  end

  describe "a commodity" do
    let(:gold) { create(:commodity, symbol: "GC=F", name: "Gold") }
    let(:contracts) { "Commodity prices here are those of futures contracts, which expire." }

    before { [gold, apple].each { |asset| trade(asset) } }

    it "comes with a note on what its holders really earn, on either side of a comparison", :aggregate_failures do
      simulate(gold)
      expect(page).to have_text("#{contracts} To stay invested, a holder replaces each contract with the next one, at another price, " \
                                "and can end up with more or less than this result, sometimes by a lot.")
      simulate(apple, comparison_asset_symbol: "GC=F")
      expect(page).to have_text(contracts, count: 1)
      simulate(gold, locale: :fr)
      expect(page).to have_text("Les cours des matières premières affichés ici sont ceux de contrats à terme, qui arrivent à échéance.")
    end

    it "leaves the other results without one, its own absence of prices included", :aggregate_failures do
      simulate(apple)
      expect(page).to have_css(".simulation-outcome").and have_no_text(contracts)

      gold.asset_values.delete_all
      simulate(apple, comparison_asset_symbol: "GC=F")
      expect(page).to have_css(".simulation-outcome").and have_no_text(contracts)
    end
  end

  describe "the simulations of the day" do
    before { trade(apple) }

    it "are counted for a guest, down to a button that can't be pressed", :aggregate_failures do
      already_run(3)
      simulate(apple)
      expect(page).to have_text("1 simulation left today.")
      expect(page).to have_link("Sign up to run as many as you like", href: new_user_registration_path)

      simulate(apple, amount: 200)
      expect(page).to have_css(".simulation-outcome").and have_text("You've run your 5 simulations of the day.")
      expect(page).to have_button("Calculate", disabled: true)
    end

    it "leave the page's own example to be read once they are used up", :aggregate_failures do
      trade(create(:etf, symbol: "SPY"))
      already_run(5)
      visit investment_simulations_path

      expect(page).to have_css(".simulation-outcome").and have_button("Calculate", disabled: true)
    end

    it "have no limit for a signed-in user", :aggregate_failures do
      login_as(create(:user), scope: :user)
      already_run(5)
      simulate(apple)

      expect(page).to have_css(".simulation-outcome").and have_button("Calculate")
      expect(page).to have_no_text(/simulations? left|Sign up/)
    end

    context "with a guest who signs in to run one more" do
      def ask_and_sign_in(amount:)
        user = create(:user)
        already_run(5)
        simulate(apple, amount: amount, locale: :fr)
        fill_in "user_email", with: user.email
        fill_in "user_password", with: user.password
        find(".auth-form [type=submit]").click
      end

      it "runs the one asked for", :aggregate_failures do
        ask_and_sign_in(amount: 150)

        expect(page).to have_current_path(%r{\A/fr/investment_simulations\?})
        expect(page).to have_field("amount", with: "150").and have_css(".simulation-outcome", text: "Apple")
      end

      it "opens the French simulator if the address was too long to keep" do
        ask_and_sign_in(amount: "150#{' ' * 1500}")

        expect(page).to have_current_path("/fr/investment_simulations")
      end
    end
  end
end
