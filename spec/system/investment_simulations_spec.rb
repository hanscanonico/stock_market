# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Investment Simulations" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test)
    create(:stock)
  end

  describe "simulation limit notice for guests" do
    context "when below the daily limit" do
      it "shows remaining count and a sign-up CTA link" do
        visit investment_simulations_path

        expect(page).to have_text(
          I18n.t("investment_simulations.form.remaining", count: Entitlement::GUEST_DAILY_SIMULATIONS)
        )
        expect(page).to have_link(
          I18n.t("investment_simulations.form.sign_up_cta"),
          href: new_user_registration_path
        )
      end
    end

    context "when the daily limit is reached" do
      before do
        cookie_val = { count: Entitlement::GUEST_DAILY_SIMULATIONS, date: Date.current.to_s }.to_json
        page.driver.browser.set_cookie(
          "investment_simulation_count=#{CGI.escape(cookie_val)}"
        )
      end

      it "shows the limit-reached message with a sign-up link" do
        visit investment_simulations_path

        expect(page).to have_text(
          I18n.t("investment_simulations.form.limit_reached", limit: Entitlement::GUEST_DAILY_SIMULATIONS)
        )
        expect(page).to have_link(
          I18n.t("investment_simulations.form.sign_up_link"),
          href: new_user_registration_path
        )
      end

      context "with a visitor who signs in from the French simulator" do
        let(:stock) { create(:stock, name: "Kept Corp") }

        before do
          create(:stock_value, asset: stock, date: Date.new(2024, 3, 1), close: 100.0)
          create(:stock_value, asset: stock, date: Date.new(2024, 4, 1), close: 110.0)
        end

        def ask_and_sign_in(amount:)
          user = create(:user)
          visit investment_simulations_path(asset_symbol: stock.symbol, amount: amount, start_date: "2024-03-01",
                                            end_date: "2024-04-01", frequency: "monthly", locale: :fr)
          fill_in "user_email", with: user.email
          fill_in "user_password", with: user.password
          find(".auth-form [type=submit]").click
        end

        it "runs the simulation asked for", :aggregate_failures do
          ask_and_sign_in(amount: 200)

          expect(page).to have_current_path(%r{\A/fr/investment_simulations\?})
          expect(page).to have_text("Entre mars 2024 et avril 2024")
        end

        it "opens the empty French simulator if the address was too long to keep" do
          ask_and_sign_in(amount: "200#{' ' * 1500}")

          expect(page).to have_current_path("/fr/investment_simulations")
        end
      end

      it "disables the Calculate button" do
        visit investment_simulations_path

        expect(page).to have_button(
          I18n.t("investment_simulations.form.calculate"), disabled: true
        )
      end

      it "does not show the remaining count CTA" do
        visit investment_simulations_path

        expect(page).to have_no_link(I18n.t("investment_simulations.form.sign_up_cta"))
      end
    end
  end

  describe "error messages" do
    let(:stock) { create(:stock) }

    context "when asset is selected but no amount is chosen" do
      it "shows a no_amount error message" do
        visit investment_simulations_path(asset_symbol: stock.symbol, start_date: 1.month.ago.to_date.to_s)

        expect(page).to have_css(".alert-error")
        expect(page).to have_text(I18n.t("investment_simulations.errors.no_amount"))
      end
    end

    context "when start date is missing" do
      it "shows a no_start_date error message" do
        visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100)

        expect(page).to have_css(".alert-error")
        expect(page).to have_text(I18n.t("investment_simulations.errors.no_start_date"))
      end
    end

    context "when start date is after end date" do
      it "shows a start_after_end error message" do
        visit investment_simulations_path(
          asset_symbol: stock.symbol,
          amount: 100,
          start_date: 1.month.ago.to_date.to_s,
          end_date: 2.months.ago.to_date.to_s
        )

        expect(page).to have_css(".alert-error")
        expect(page).to have_text(I18n.t("investment_simulations.errors.start_after_end"))
      end
    end

    context "with a period that has yet to begin" do
      it "says that the start can't be in the future, in both languages", :aggregate_failures do
        { "/investment_simulations" => "Start date can't be in the future.",
          "/fr/investment_simulations" => "La date de début ne peut pas être dans le futur." }.each do |path, message|
          visit "#{path}?#{{ asset_symbol: stock.symbol, amount: 100, start_date: 1.month.from_now.to_date, end_date: 1.year.from_now.to_date }.to_query}"

          expect(page).to have_css(".alert-error", text: message)
        end
      end
    end

    context "when asset has no price data" do
      it "shows a no_data error message" do
        visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, start_date: 1.month.ago.to_date.to_s)

        expect(page).to have_css(".alert-error")
        expect(page).to have_text(I18n.t("investment_simulations.errors.no_data"))
      end
    end

    context "on fresh page load" do
      it "shows no error message" do
        visit investment_simulations_path

        expect(page).to have_no_css(".alert-error")
      end
    end
  end

  describe "a comparison asset with no price in the period" do
    let(:stock) { create(:stock, name: "Main Corp") }
    let(:comparison) { create(:stock, name: "Late Listing Corp") }

    before do
      create(:stock_value, asset: stock, date: Date.new(2024, 3, 1), close: 100.0)
      create(:stock_value, asset: stock, date: Date.new(2024, 4, 15), close: 110.0)
      create(:stock_value, asset: comparison, date: Date.new(2024, 6, 3), close: 50.0)
    end

    it "shows the main results without a comparison section" do
      visit investment_simulations_path(asset_symbol: stock.symbol, comparison_asset_symbol: comparison.symbol,
                                        amount: 100, start_date: "2024-03-01", end_date: "2024-04-15")

      expect(page).to have_css(".simulation-results-card", text: "Main Corp")
      expect(page).to have_no_text(I18n.t("investment_simulations.results.comparison_heading"))
      expect(page).to have_no_css(".alert-error")
    end
  end

  describe "the period of the results" do
    let(:stock) { create(:stock) }

    before do
      create(:stock_value, asset: stock, date: Date.new(2020, 4, 1), close: 100.0)
      create(:stock_value, asset: stock, date: Date.new(2020, 8, 3), close: 120.0)
    end

    { nil => "From April 2020 to August 2020", :fr => "Entre avril 2020 et août 2020" }.each do |locale, period|
      it "names its months in the language of the page [#{locale || :en}]" do
        visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, start_date: "2020-04-01",
                                          end_date: "2020-08-03", locale: locale)

        expect(page).to have_css(".simulation-period", text: period)
      end
    end

    it "starts at the first purchase that had a price" do
      visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, start_date: "2019-01-01",
                                        end_date: "2020-08-03")

      expect(page).to have_css(".simulation-period", text: "From April 2020 to August 2020", count: 1)
    end

    it "buys nothing after today", :aggregate_failures do
      travel_to Date.new(2020, 8, 5)
      visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, start_date: "2020-04-01",
                                        end_date: "2030-12-31")

      expect(page).to have_css(".simulation-period", text: "From April 2020 to August 2020")
      expect(page).to have_css(".result-card", text: /TOTAL INVESTED\s*\$500.00/i)
      expect(page).to have_field("end_date", with: "2020-08-05")
    end

    context "with a comparison" do
      let(:periods) { page.all(".simulation-period").map(&:text) }

      def compare_with(other)
        visit investment_simulations_path(asset_symbol: stock.symbol, comparison_asset_symbol: other.symbol, amount: 100,
                                          start_date: "2020-04-01", end_date: "2020-08-03")
      end

      it "gives the other asset its own period if it has prices from later on" do
        later = create(:stock)
        create(:stock_value, asset: later, date: Date.new(2020, 6, 1), close: 50.0)
        compare_with(later)

        expect(periods).to eq(["From April 2020 to August 2020", "From June 2020 to August 2020"])
      end

      it "gives one period for two assets bought from the same day" do
        other = create(:stock)
        create(:stock_value, asset: other, date: Date.new(2020, 4, 1), close: 50.0)
        compare_with(other)

        expect(periods).to eq(["From April 2020 to August 2020"])
      end
    end
  end

  describe "the figures of two assets" do
    let(:winner) { stock_going_from_100_to(150) }
    let(:loser) { stock_going_from_100_to(80) }

    def stock_going_from_100_to(close)
      create(:stock, currency: "USD").tap do |asset|
        seed_asset_values(asset, [Date.new(2026, 1, 2), Date.new(2026, 1, 30)]) { |_, i| { close: i.zero? ? 100.0 : close } }
      end
    end

    def compare(main, other)
      visit investment_simulations_path(asset_symbol: main.symbol, comparison_asset_symbol: other.symbol, amount: 1000,
                                        start_date: "2026-01-02", end_date: "2026-01-30")
    end

    def shown(selector) = page.all(selector).map(&:text)

    it "are each asset's own, then what the first one made more than the second", :aggregate_failures do
      compare(winner, loser)

      expect(shown(".result-value")).to eq(["$1,000.00", "$1,500.00", "+$500.00", "+50.00%", "$1,000.00", "$800.00", "-$200.00", "-20.00%"])
      expect(shown(".difference-value.positive")).to eq(["+70.00%", "+$700.00"])
    end

    it "give a negative difference for a first asset that did worse" do
      compare(loser, winner)

      expect(shown(".difference-value.negative")).to eq(["-70.00%", "-$700.00"])
    end
  end

  describe "two assets in different currencies" do
    let(:french) { create(:stock, symbol: "MC.PA", currency: "EUR") }
    let(:american) { create(:stock, symbol: "AAPL", currency: "USD") }

    before { [french, american].each { |asset| create(:stock_value, asset: asset, date: Date.new(2026, 1, 2), close: 50) } }

    def compare(main, other, **)
      visit investment_simulations_path(asset_symbol: main.symbol, comparison_asset_symbol: other.symbol, amount: 100, start_date: "2026-01-01", **)
    end

    it "gives no difference in value, and says why in the language of the page", :aggregate_failures do
      compare(french, american)
      expect(page).to have_text("Return Difference:").and have_text("These two results are in different currencies.").and have_no_text("Value Difference:")

      compare(french, american, locale: :fr)
      expect(page).to have_text("Différence de rendement").and have_text("Chaque rendement est dans la devise de l'actif, sans les variations de change.").and have_no_text("Différence de valeur")
    end

    it "keeps the difference in value of two assets in one currency", :aggregate_failures do
      other = create(:stock, symbol: "MSFT", currency: "USD")
      create(:stock_value, asset: other, date: Date.new(2026, 1, 2), close: 50)
      compare(american, other)

      expect(page).to have_text("Value Difference:").and have_no_text("different currencies")
    end
  end

  describe "a commodity" do
    let(:gold) { create(:commodity, symbol: "GC=F", name: "Gold") }
    let(:stock) { create(:stock, symbol: "AAPL") }
    let(:contracts) { "Commodity prices here are those of futures contracts, which expire." }

    before { [gold, stock].each { |asset| seed_asset_values(asset, [Date.new(2026, 1, 2), Date.new(2026, 2, 2)]) { { close: 100.0 } } } }

    def simulate(asset, **) = visit(investment_simulations_path(asset_symbol: asset.symbol, amount: 100, start_date: "2026-01-01", end_date: "2026-02-28", **))

    it "comes with a note on what its holders really earn, on either side of a comparison", :aggregate_failures do
      simulate(gold)
      expect(page).to have_text("#{contracts} To stay invested, a holder replaces each contract with the next one, at another price, " \
                                "and can end up with more or less than this result, sometimes by a lot.")
      simulate(stock, comparison_asset_symbol: gold.symbol)
      expect(page).to have_text(contracts, count: 1)
      simulate(gold, locale: :fr)
      expect(page).to have_text("Les cours des matières premières affichés ici sont ceux de contrats à terme, qui arrivent à échéance. " \
                                "Pour rester investi, un détenteur remplace chaque contrat par le suivant, à un autre prix, " \
                                "et peut obtenir plus ou moins que ce résultat, parfois de beaucoup.")
    end

    it "keeps each French colon beside its label, on narrow screens too", :aggregate_failures do
      simulate(stock, comparison_asset_symbol: gold.symbol, locale: :fr)

      labels = page.all(".difference-label, .detail-label").map { |label| label.native.text }
      expect(labels.size).to eq(7)
      expect(labels).to all(end_with("\u00a0:"))
    end

    it "leaves the other results without one", :aggregate_failures do
      simulate(stock)

      expect(page).to have_css(".simulation-results-card")
      expect(page).to have_no_text(contracts)
    end

    context "without a price in the period" do
      it "has no note beside the asset simulated alone", :aggregate_failures do
        gold.asset_values.delete_all
        simulate(stock, comparison_asset_symbol: gold.symbol)

        expect(page).to have_css(".simulation-results-card")
        expect(page).to have_no_text(contracts)
      end
    end
  end

  describe "an asset nobody can buy" do
    let(:rate) { create(:interest_rate, symbol: "^TNX", name: "US 10 Year Treasury") }

    before { create(:stock_value, asset: rate, date: Date.new(2026, 1, 2), close: 42) }

    it "is not offered, and an address naming it says why", :aggregate_failures do
      visit investment_simulations_path(asset_symbol: rate.symbol, amount: 100, start_date: "2026-01-01")

      expect(page).to have_css(".alert-error", text: "^TNX is the yield of the US 10 Year Treasury: a rate, not a price")
      expect(page).to have_no_css(".simulation-results-card").and have_no_css("option[value='^TNX']", visible: :all)
      expect(page).to have_css("[data-category='index']").and have_no_css("[data-category='interest_rate']")
    end

    it "gets the reason that fits it, in the language of the page", :aggregate_failures do
      create(:index, symbol: "^VIX", name: "CBOE Volatility Index")
      visit investment_simulations_path(asset_symbol: "^VIX", amount: 100, start_date: "2026-01-01")
      expect(page).to have_css(".alert-error", text: "CBOE Volatility Index (^VIX) isn't a price anyone can buy at")

      visit investment_simulations_path(asset_symbol: rate.symbol, amount: 100, start_date: "2026-01-01", locale: :fr)
      expect(page).to have_css(".alert-error", text: "^TNX (Taux américain à 10 ans) est un taux, pas un prix")
    end

    it "is not offered in the list of a category either" do
      visit asset_options_investment_simulations_path(category: "interest_rate")

      expect(page).to have_no_css("option[value='^TNX']", visible: :all)
    end
  end

  describe "a loss too small for the return to show" do
    it "gives the loss, and a return of zero", :aggregate_failures do
      asset = create(:stock)
      create(:stock_value, asset: asset, date: Date.new(2024, 3, 1), close: 100.0)
      create(:stock_value, asset: asset, date: Date.new(2024, 3, 20), close: 99.996)

      visit investment_simulations_path(asset_symbol: asset.symbol, amount: 1000, frequency: "monthly",
                                        start_date: "2024-03-01", end_date: "2024-03-20")

      expect(page).to have_css(".result-card", text: "Gain / Loss -$0.0400", normalize_ws: true)
      expect(page).to have_css(".result-card", text: "Return +0.00%", normalize_ws: true)
    end
  end

  describe "the average and last prices" do
    def prices_of(asset, first:, last:)
      { Date.new(2024, 3, 1) => first, Date.new(2024, 4, 1) => last }.each do |date, price|
        create(:stock_value, asset: asset, date: date, open: price, high: price, low: price, close: price)
      end
      visit investment_simulations_path(asset_symbol: asset.symbol, amount: 100, start_date: "2024-03-01",
                                        end_date: "2024-04-02", frequency: "monthly")
      all(".detail-row").last(2).map { |row| row.find(".detail-value").text }
    end

    it "are written in the unit of the instrument", :aggregate_failures do
      expect(prices_of(create(:foreign_exchange, currency: "USD"), first: 1.0831, last: 1.0712))
        .to eq(["$1.0771", "$1.0712"])
      expect(prices_of(create(:index, currency: "EUR"), first: 8000, last: 8221.56)).to eq(["8,109.27", "8,221.56"])
      expect(prices_of(create(:stock, currency: "EUR"), first: 100, last: 110)).to eq(["€104.76", "€110.00"])
    end
  end

  describe "the frequency of a run" do
    let(:stock) { create(:stock) }
    let(:frequency_label) { I18n.t("investment_simulations.form.frequency") }

    before do
      create(:stock_value, asset: stock, date: Date.new(2022, 3, 1), close: 100.0)
      create(:stock_value, asset: stock, date: Date.new(2024, 3, 1), close: 120.0)
    end

    it "stays Yearly for the next run after a yearly run" do
      visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, frequency: "yearly",
                                        start_date: "2022-03-01", end_date: "2024-03-01")

      expect(page).to have_select(frequency_label, selected: I18n.t("investment_simulations.form.yearly"))

      fill_in "amount", with: 250
      click_button I18n.t("investment_simulations.form.calculate")

      total_invested = I18n.t("investment_simulations.results.cards.total_invested")
      # Yearly buys in March 2022 and 2023; monthly would invest 24 × 250.
      expect(page).to have_css(".result-card", text: "#{total_invested} $500.00", normalize_ws: true)
    end

    context "with a frequency the form does not offer" do
      it "still renders the form" do
        visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, frequency: "weekly",
                                          start_date: "2022-03-01", end_date: "2024-03-01")

        expect(page).to have_select(frequency_label, options: [I18n.t("investment_simulations.form.monthly"),
                                                               I18n.t("investment_simulations.form.yearly")])
      end
    end
  end

  describe "simulation limit notice for signed-in users" do
    it "does not show any limit notice" do
      user = create(:user, confirmed_at: Time.current)
      login_as(user, scope: :user)

      visit investment_simulations_path

      expect(page).to have_no_css(".simulation-limit-notice")
    end
  end
end
