# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Screeners" do
  let(:free_user) { create(:user) }
  let(:pro_user)  { create(:user, :pro) }

  describe "GET /screeners" do
    context "when not signed in" do
      it "says what an account adds, and what is free", :aggregate_failures do
        get screeners_path
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.at_css("main").text.squish)
          .to include("Set your own condition Any of #{IndicatorConfig::REGISTRY.size} indicators, with your own numbers",
                      "Sign up for free Free: 5 searches a day and 1 saved search. No card.")
      end

      it "shows a ready-made list in place of a scan someone shared, which signing in opens", :aggregate_failures do
        create(:stock_value, asset: create(:stock))
        shared = screeners_path(indicator_kind: "rsi", period: 14, output: "value", comparator: "is_below", threshold: 30)
        get shared

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.at_css("#ready_screen")).to be_present
        expect(session["user_return_to"]).to eq(shared)
      end

      it "keeps an address that the session can hold", :aggregate_failures do
        long = screeners_path(indicator_kind: "x" * 1450)
        ["/screeners?indicator_kind=#{'x' * 1500}", "/screeners?period=14#{'&period=14' * 130}", long].each { |address| get address }

        expect(response).to have_http_status(:ok)
        expect(session["user_return_to"]).to eq(long)
      end

      it "returns to the page itself from an address too long for the session", :aggregate_failures do
        ["/screeners?indicator_kind=#{'x' * 1500}", "/screeners?period=14#{'&period=14' * 130}"].each do |address|
          get address
          expect(session["user_return_to"]).to eq("/screeners")
        end
      end

      it "is where signing in leads, unless another page came after it or needed an account", :aggregate_failures do
        returns = lambda do |page, **headers|
          get page, headers: headers
          session["user_return_to"]
        end

        expect(returns.call("/stock-alerts")).to eq("/indicator_alerts")
        expect(returns.call("/fr/screeners", "X-Sec-Purpose" => "prefetch")).to eq("/indicator_alerts")
        expect(returns.call("/fr/screeners")).to eq("/fr/screeners")
        expect(returns.call("/screeners/oversold-stocks")).to eq("/screeners")
        expect(returns.call("/watchlist")).to eq("/watchlist")
        expect(returns.call("/screeners")).to eq("/watchlist")
      end

      it "does not show the screener form" do
        get screeners_path
        expect(response.body).not_to include('name="indicator_kind"')
      end
    end

    context "when signed in as a free user" do
      before { sign_in free_user }

      it "returns 200" do
        get screeners_path
        expect(response).to have_http_status(:ok)
      end

      it "shows the screener form" do
        get screeners_path
        expect(response.body).to include('name="indicator_kind"')
      end

      it "lists the ready-made screens until something is asked for", :aggregate_failures do
        free_user.watchlist_items.create!(asset: create(:stock_value).asset)
        lists = lambda do |**asked|
          get screeners_path(asked)
          response.parsed_body.at_css("#ready_screen")
        end

        expect(lists.call).to be_present
        expect(lists.call(sort: "value", indicator_kind: "")).to be_present
        expect(lists.call(category: "watchlist")).to be_nil
        expect(lists.call(indicator_kind: "rsi", period: 14, output: "value", comparator: "is_below", threshold: 30)).to be_nil
      end

      it "shows the remaining scans counter" do
        get screeners_path
        expect(response.body).to include(I18n.t("screener.scans_remaining", count: 5))
      end

      context "with valid screener params" do
        let!(:stock) { create(:stock) }

        before do
          20.times do |i|
            create(:stock_value, asset: stock, date: (25 - i).days.ago, close: 100.0 + (i * 2.0))
          end
        end

        it "returns 200 with results" do
          get screeners_path, params: {
            indicator_kind: "rsi",
            period: 14,
            output: "value",
            comparator: "is_above",
            threshold: "1"
          }
          expect(response).to have_http_status(:ok)
        end
      end

      it "names a period out of range in French" do
        get screeners_path(locale: :fr), params: { indicator_kind: "ema", period: 0, output: "value", comparator: "is_above", threshold: "1" }

        expect(response.parsed_body.css(".alert-error").map { |alert| alert.text.squish }).to eq(["Période doit être un nombre entier entre 2 et 250 pour cet indicateur"])
      end

      context "when the daily limit is reached" do
        before do
          5.times { create(:screener_usage, user: free_user, scan_date: Date.current) }
        end

        it "shows the upgrade gate for a new scan" do
          get screeners_path, params: {
            indicator_kind: "rsi",
            period: 14,
            output: "value",
            comparator: "is_above",
            threshold: "1"
          }
          expect(CGI.unescapeHTML(response.body)).to include(I18n.t("gates.screener_limit", limit: Entitlement::FREE_DAILY_SCREENER_SCANS))
        end

        it "still returns results for an already-recorded fingerprint" do
          stock = create(:stock)
          20.times do |i|
            create(:stock_value, asset: stock, date: (25 - i).days.ago, close: 100.0 + (i * 2.0))
          end

          params = {
            indicator_kind: "rsi",
            period: 14,
            output: "value",
            comparator: "is_above",
            threshold: "1",
            category: "all"
          }
          fingerprint = Digest::SHA256.hexdigest(
            ["rsi", 14, {}, "value", "is_above", BigDecimal(1), nil, nil, nil, "all"].to_json
          )
          create(:screener_usage, user: free_user, scan_date: Date.current, fingerprint:)

          get screeners_path, params: params
          expect(response.body).not_to include(I18n.t("gates.screener_limit", limit: Entitlement::FREE_DAILY_SCREENER_SCANS))
        end
      end
    end

    context "when signed in as a pro user" do
      before { sign_in pro_user }

      it "returns 200" do
        get screeners_path
        expect(response).to have_http_status(:ok)
      end

      it "shows the screener form" do
        get screeners_path
        expect(response.body).to include('name="indicator_kind"')
      end

      it "does not show a remaining scans counter" do
        get screeners_path
        expect(response.body).not_to include("free scan")
      end

      context "with valid screener params" do
        let!(:stock) { create(:stock) }

        before do
          20.times do |i|
            create(:stock_value, asset: stock, date: (25 - i).days.ago, close: 100.0 + (i * 2.0))
          end
        end

        it "returns 200 with results" do
          get screeners_path, params: {
            indicator_kind: "rsi",
            period: 14,
            output: "value",
            comparator: "is_above",
            threshold: "1"
          }
          expect(response).to have_http_status(:ok)
        end
      end

      context "with a saved_screener_id" do
        let(:run_params) do
          { indicator_kind: "rsi", period: 14, output: "value",
            comparator: "is_above", threshold: "1" }
        end

        it "shows rename and delete controls instead of the create form" do
          saved = create(:saved_screener, user: pro_user, name: "My screen")

          get screeners_path, params: run_params.merge(saved_screener_id: saved.id)

          expect(response.body).to include(%(value="My screen"))
          expect(response.body).to include(I18n.t("saved_screeners.form.rename"))
          expect(response.body).not_to include(I18n.t("saved_screeners.form.name_placeholder"))
        end

        it "falls back to the create form for another user's screen" do
          saved = create(:saved_screener, user: free_user)

          get screeners_path, params: run_params.merge(saved_screener_id: saved.id)

          expect(response.body).to include(I18n.t("saved_screeners.form.name_placeholder"))
          expect(response.body).not_to include(I18n.t("saved_screeners.form.rename"))
        end
      end
    end
  end

  describe "GET /screeners with the column headers" do
    before do
      sign_in free_user
      { "AAA" => 200.0, "ZZZ" => 100.0 }.each do |symbol, first_close|
        seed_asset_values(create(:stock, symbol: symbol), (1..20).map { |i| (25 - i).days.ago.to_date }) do |_date, i|
          { close: first_close + i }
        end
      end
    end

    def symbols = response.parsed_body.css(".instrument-name span:first-child").map(&:text)
    def active_header = response.parsed_body.css(".sort-link--active").map(&:text)

    it "sorts from the first page again, keeping the scan and the rows per page", :aggregate_failures do
      get screeners_path, params: { indicator_kind: "rsi", period: 14, output: "value", comparator: "is_above",
                                    threshold: "1", items: 1, page: 2 }
      expect([symbols, active_header]).to eq([["ZZZ"], ["Symbol"]])

      get response.parsed_body.at_xpath("//a[text()='Price']")[:href]
      expect([symbols, active_header]).to eq([["ZZZ"], ["Price"]])

      get response.parsed_body.at_xpath("//a[text()='Symbol']")[:href]
      expect([symbols, active_header]).to eq([["AAA"], ["Symbol"]])
    end

    { "symbol" => "Symbol", "name" => "Name", "value" => "Value", "current_price" => "Price" }.each do |sort, heading|
      it "marks the heading of the order by #{sort}, and no other" do
        get screeners_path, params: { indicator_kind: "rsi", period: 14, output: "value", comparator: "is_above", threshold: "1", sort: sort }

        sorted = response.parsed_body.css("th[aria-sort]")
        expect(sorted.map { |th| [th["aria-sort"], th.css("a[aria-current=true]").text] }).to eq([["ascending", heading]])
      end
    end
  end

  describe "GET /screeners for an empty watchlist" do
    before { sign_in free_user }

    it "says the list is empty and uses no scan", :aggregate_failures do
      expect do
        get screeners_path, params: { indicator_kind: "rsi", period: 14, output: "value",
                                      comparator: "is_above", threshold: "1", category: "watchlist" }
      end.not_to change(ScreenerUsage, :count)

      expect(response.body).to include(I18n.t("watchlist.empty"))
      expect(response.body).not_to include(I18n.t("screener.results.empty"), I18n.t("saved_screeners.form.save"))
    end

    it "still offers to rename or delete the saved search that was run", :aggregate_failures do
      saved = create(:saved_screener, user: free_user, name: "My dips", category: "watchlist")

      get screeners_path, params: { indicator_kind: "rsi", period: 14, output: "value", comparator: "is_below",
                                    threshold: "30", category: "watchlist", saved_screener_id: saved.id }

      expect(response.body).to include(I18n.t("watchlist.empty"), %(value="My dips"), I18n.t("saved_screeners.form.rename"))
    end
  end

  describe "GET /screeners with odd input" do
    let(:scan_params) do
      { indicator_kind: "rsi", period: 14, output: "value", comparator: "is_above", threshold: "1" }
    end

    def scan(locale: nil, **changes)
      get screeners_path(locale: locale), params: scan_params.merge(changes)
    end

    def error_messages
      response.parsed_body.css("[role=alert] p, .form-error").map { it.text.strip }
    end

    before { sign_in free_user }

    context "with a comparator the form does not offer" do
      it "shows one error for it in English and French, scanning nothing", :aggregate_failures do
        expect { scan(comparator: "bogus") }.not_to change(ScreenerUsage, :count)
        expect(response).to have_http_status(:ok)
        expect(error_messages).to eq(["Condition is not one of the choices on offer"])

        scan(comparator: "bogus", locale: :fr)
        expect(error_messages).to eq(["Condition ne fait pas partie des choix proposés"])
      end
    end

    context "with a blank comparator" do
      it "reads the blank error once, in English and in French", :aggregate_failures do
        scan(comparator: "")
        expect(error_messages).to eq(["Condition can't be blank"])

        scan(comparator: "", locale: :fr)
        expect(error_messages).to eq(["Condition doit être remplie"])
      end
    end

    ["abc", "12abc", "1,5", "NaN", "Infinity"].each do |typed|
      context "with the threshold #{typed.inspect}" do
        it "shows one threshold error in English and French, scanning nothing", :aggregate_failures do
          expect { scan(threshold: typed) }.not_to change(ScreenerUsage, :count)
          expect(error_messages).to eq(["Value must be a number, written with a point for decimals (for example 1.5)"])

          scan(threshold: typed, locale: :fr)
          expect(error_messages).to eq(["Valeur doit être un nombre, avec un point pour les décimales (par exemple 1.5)"])
        end
      end
    end

    context "with the threshold \"1e3\"" do
      it "scans" do
        expect { scan(threshold: "1e3") }.to change(ScreenerUsage, :count).by(1)
      end
    end
  end

  describe "GET /screeners/:slug" do
    it "is open to visitors and indexable", :aggregate_failures do
      get "/screeners/overbought-stocks"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("<title>Overbought Stocks: RSI Above 70").and include('hreflang="fr"')
      expect(response.body).not_to include("noindex")
    end

    it "gives the front page's frame the card alone, whose choices are links that work without it", :aggregate_failures do
      seed_average_crossing(create(:stock, symbol: "ROSE"), before: 99, last: 104, on: Date.new(2026, 12, 18))
      get "/fr/screeners/stocks-crossing-above-200-day-moving-average", headers: { "Turbo-Frame" => "ready_screen" }

      expect(response.parsed_body.css("h1")).to be_empty
      card = response.parsed_body.at_css("turbo-frame#ready_screen")
      expect(card.css("tbody tr").map { |row| row.at_css("th").text.squish }).to match([/\AROSE/])
      expect(card.at_css("[aria-current]").text.squish).to eq("viennent de dépasser leur moyenne à 200 jours 1")
      titles = card.css(".choice-card-choices a").map do |choice|
        get choice["href"]
        expect(response.parsed_body.at_css("[aria-current=true]").text).to eq(choice.text)
        response.parsed_body.at_css("h1").text.tr("\u00a0", " ")
      end
      expect(titles).to eq(["Actions survendues : RSI sous 30", "Actions surachetées : RSI au-dessus de 70",
                            "Actions qui viennent de dépasser leur moyenne à 200 jours", "Actions qui viennent de passer sous leur moyenne à 200 jours"])
    end

    it "answers that frame before any price is stored" do
      get "/screeners/oversold-stocks", headers: { "Turbo-Frame" => "ready_screen" }

      expect(response.parsed_body.text.squish).to eq(I18n.t("movers.no_prices"))
    end

    it "says how often trading on it beat holding, only once that is known", :aggregate_failures do
      seed_average_crossing(create(:stock, symbol: "ROSE"), before: 99, last: 104, on: Date.new(2026, 12, 18))
      get "/screeners/oversold-stocks"
      expect(response.body).not_to include("Would trading on it have worked?")

      store_screen_studies("rsi_30_70" => 0, "200_day_average" => 2)
      create(:arena_backtest, :example, example_key: "200_day_average", example_symbol: "AAPL")
      answers = %w[oversold-stocks stocks-crossing-below-200-day-moving-average].map do |slug|
        get "/screeners/#{slug}"
        response.parsed_body.at_css(".ready-screen-study p").text.squish
      end

      expect(answers).to eq(["Rarely. Over ten years, buying below 30 and selling above 70 made more than simply holding on 0% of 4 US stocks.",
                             "Often. Over ten years, owning a stock only above its 200-day average made more than simply holding " \
                             "on 50% of 4 US stocks. See that test on Apple"])
    end

    it "never shows a listed RSI as sitting on the threshold", :aggregate_failures do
      create(:stock, symbol: "V")
      match = Screeners::ReadyScreensService::Match.new(symbol: "V", name: "Visa Inc.", value: 70.0012)
      result = Screeners::ReadyScreensService::Result.new(session_date: Date.new(2026, 12, 18),
                                                          matches: { "overbought-stocks" => [match] })
      allow(Screeners::ReadyScreensService).to receive(:call).and_return(result)

      [screeners_path, "/screeners/overbought-stocks", "/fr/screeners/overbought-stocks"].each do |path|
        get path
        expect(response.parsed_body.at_css("td.screen-value").text.squish).to eq(path.start_with?("/fr") ? "70,001" : "70.001")
      end
    end

    it "answers 404 for a screen that does not exist" do
      get "/screeners/unknown-stocks"

      expect(response).to have_http_status(:not_found)
    end
  end
end
