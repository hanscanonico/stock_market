# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Comparisons" do
  include ActiveSupport::Testing::TimeHelpers

  let(:html) { response.parsed_body }
  let(:site) { SeoHelper::SITE_URL }

  before do
    travel_to(Date.new(2026, 12, 22))
    { %w[NVDA AMD] => Date.new(2021, 1, 4), %w[MSFT BRK-B BNY JPM] => Date.new(2026, 12, 1) }.each do |symbols, from|
      symbols.each { |symbol| seed_closes(create(:stock, symbol: symbol), from: from, to: Date.new(2026, 12, 21)) }
    end
  end

  describe "a popular pair" do
    it "is public, indexable and linked to its French twin", :aggregate_failures do
      get "/compare/nvda-vs-amd"

      expect(response).to have_http_status(:ok)
      expect(html.at_css("h1").text).to eq("NVDA vs AMD")
      expect(html.at_css('meta[name="robots"]')).to be_nil
      expect(html.at_css('link[rel="canonical"]')["href"]).to eq("#{site}/compare/nvda-vs-amd")
      expect(html.at_css('link[hreflang="fr"]')["href"]).to eq("#{site}/fr/compare/nvda-vs-amd")
    end

    it "answers in French" do
      get "/fr/compare/nvda-vs-amd"

      expect(html.at_css("title").text).to eq("NVDA vs AMD\u00a0: rendements et graphique comparés | VantageLedger")
    end

    it "puts a header on every row and column", :aggregate_failures do
      get "/compare/nvda-vs-amd"

      expect(html.css("thead th").map(&:text)).to eq(%w[Figure NVDA AMD])
      expect(html.css("th.compared-mark").map(&:text)).to eq(%w[NVDA AMD])
      expect(html.css("tbody th").map { |header| header.text.squish }).to include("Price Close Dec 21", "Since the previous close", "1 week", "5 years", "Below the 52-week high")
    end
  end

  describe "one address per pair" do
    {
      "/compare/amd-vs-nvda" => "/compare/nvda-vs-amd",
      "/compare/NVDA-vs-AMD" => "/compare/nvda-vs-amd",
      "/fr/compare/amd-vs-nvda" => "/fr/compare/nvda-vs-amd",
      "/compare/msft-vs-amd" => "/compare/amd-vs-msft",
      "/compare/AMD-VS-MSFT" => "/compare/amd-vs-msft",
      "/compare/jpm-vs-bk" => "/compare/bny-vs-jpm"
    }.each do |from, to|
      it "sends #{from} to #{to}" do
        get from

        expect(response).to redirect_to(to).and have_http_status(:moved_permanently)
      end
    end

    it "keeps the dash of a share class and leaves other pairs out of search", :aggregate_failures do
      get "/compare/brk-b-vs-nvda"

      expect(response).to have_http_status(:ok)
      expect(html.at_css('meta[name="robots"]')["content"]).to eq("noindex")
    end
  end

  describe "the figures" do
    let(:rows) { html.css("tbody tr").to_h { |row| [row.at_css("th").text, row.css("td")] } }

    before do
      { "RISE" => [100.0, 160.0, 200.0], "SINK" => [100.0, 100.0, 80.0] }.each do |symbol, closes|
        dates = [Date.new(2025, 12, 22), Date.new(2026, 12, 15), Date.new(2026, 12, 21)]
        seed_asset_values(create(:stock, symbol: symbol), dates) { |_date, i| { close: closes[i] } }
      end
    end

    it "puts each stock's own in its column", :aggregate_failures do
      get "/compare/rise-vs-sink"

      expect(rows.transform_values { |cells| cells.map { |cell| cell.text.strip } }).to include(
        "1 week" => %w[+25.00% −20.00%], "1 month" => %w[— —],
        "1 year" => %w[+100.00% −20.00%], "Below the 52-week high" => ["At its high", "20.00%"]
      )
      expect(rows["1 week"].map { |cell| cell.at_css("span")["class"] })
        .to eq(["article-figure article-up", "article-figure article-down"])
    end
  end

  describe "the current prices" do
    include_context "with live quotes"

    def rows(group) = html.css("tbody")[group].css("tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }

    before do
      travel_to Time.utc(2026, 12, 22, 20, 15)
      Asset.find_by!(symbol: "NVDA").update!(current_price: 200, current_price_date: Date.new(2026, 12, 21), daily_change_percent: -1.5)
      publish(live_quote("AMD", price: 102.5))
    end

    it "stand apart from the figures of the last close, each with its own date", :aggregate_failures do
      get "/compare/nvda-vs-amd"

      expect(rows(0)).to eq([["Price", "$200.00 Close Dec 21", "$102.50 Live"],
                             ["Since the previous close", "▼ -1.50%", "▲ +2.50%"]])
      expect(rows(1).first).to eq(["Figures at the close of Dec 21, 2026, total return with dividends reinvested."])
      expect(html.at_css("tbody:last-child th")["scope"]).to eq("rowgroup")
      expect(html.at_css(".compare-table")["aria-label"])
        .to eq("NVDA and AMD: current price, and returns to the close of Dec 21, 2026")
    end

    it "don't pass for the end of the returns, which is that of the last session in common", :aggregate_failures do
      late = create(:stock, symbol: "LATE", current_price: 50, current_price_date: Date.new(2026, 12, 18))
      seed_closes(late, from: Date.new(2020, 1, 2), to: Date.new(2026, 12, 18), start: 40.0)
      Asset.find_by!(symbol: "NVDA").update!(current_price: 999)
      get "/compare/late-vs-nvda"

      expect(rows(0).first.last).to eq("$999.00 Close Dec 21")
      expect(html.text).to include("The returns of both end on Dec 18, 2026, the last session the two have in common.")

      get "/fr/compare/late-vs-nvda"
      expect(response.parsed_body.text).to include("Les rendements des deux s'arrêtent au 18 décembre 2026")
    end

    it "are asked for again by the page, in the reader's language" do
      get "/fr/compare/nvda-vs-amd"

      expect(html.at_css("#live_list")["data-live-quotes-url-value"]).to eq("/fr/live-prices?compared=true&symbols=NVDA%2CAMD")
    end

    it "give the state that they share once, on the page and at each update", :aggregate_failures do
      travel_to Time.utc(2026, 12, 23, 23)
      publish(closing_quote("NVDA", price: 200), closing_quote("AMD", price: 102.5))
      get "/compare/nvda-vs-amd"

      expect(rows(0).first).to eq(["Price Close Dec 23", "$200.00", "$102.50"])
      travel_to Time.utc(2026, 12, 24, 15)
      publish(live_quote("NVDA", price: 201), live_quote("AMD", price: 103))
      get followed_address, headers: { "Accept" => "text/vnd.turbo-stream.html" }
      expect(response.parsed_body.css("template").map { |cell| cell.text.squish }).to include("Live", "$201.00", "$103.00")
    end

    it "are the last closes with the feature switched off", :aggregate_failures do
      Flipper.disable(:live_quotes)
      get "/compare/nvda-vs-amd"

      expect(rows(0).first.first(2)).to eq(["Price Close Dec 21", "$200.00"])
      expect(html.at_css("#live_list")).to be_nil
      expect(html.at_css("#pair_chart").element_children).to be_empty
    end

    describe "drawn over the day" do
      include ActiveJob::TestHelper

      def quote(symbol, price) = live_quote(symbol, price: price, points: [30, 20, 10].map { |minutes| [minutes.minutes.ago.to_i, 100.0] })
      def names = response.parsed_body.css(".pair-chart-names li").map { |name| name.text.squish }

      def ask(symbols = "NVDA,AMD")
        get "/live-prices?compared=true&symbols=#{symbols}", headers: { "Accept" => "text/vnd.turbo-stream.html" }
      end

      it "come with their page and with each answer, in the order of the page", :aggregate_failures do
        publish(quote("AMD", 102.5), quote("NVDA", 97.0))
        get "/compare/nvda-vs-amd"
        expect(names).to eq(["NVDA -3.00%", "AMD +2.50%"])

        ask
        expect(names).to eq(["NVDA -3.00%", "AMD +2.50%"])
        expect(response.parsed_body.css(".day-line")).to be_empty
      end

      it "show a dash for a share that hasn't traded yet" do
        late = live_quote("AMD", price: 102.5, points: [20, 15, 10].map { |minutes| [minutes.minutes.ago.to_i, 100.0] })
        publish(late, quote("NVDA", 97.0))
        ask

        readings = JSON.parse(response.parsed_body.at_css(".pair-chart")["data-chart-reading-points-value"])
        expect(readings.first.last).to eq("2:45 PM · NVDA 0.00% · AMD —")
      end

      it "are asked for, and the page keeps what it shows until they come", :aggregate_failures do
        get "/compare/jpm-vs-msft", headers: { "Sec-Fetch-Dest" => "document" }
        expect(RefreshLiveQuotesJob).to have_been_enqueued.with(contain_exactly("JPM", "MSFT"), day: true)
        expect(html.at_css(".pair-chart-room [aria-hidden=true]")["class"]).to include("pair-chart-awaited")

        ask("JPM,MSFT")
        expect(response.headers["X-Next-Update"]).to eq("1")
        expect(response.body).not_to include("pair_chart")
      end
    end
  end

  describe "the sentence above the table" do
    it "answers for one year and for ten", :aggregate_failures do
      %w[OLD LONG].zip([[100.0, 200.0, 300.0], [100.0, 50.0, 40.0]]) do |symbol, closes|
        seed_asset_values(create(:stock, symbol: symbol), [Date.new(2016, 12, 22), Date.new(2025, 12, 22), Date.new(2026, 12, 21)]) { |_date, i| { close: closes[i] } }
      end
      get "/compare/long-vs-old"

      expect(html.at_css("main").text.squish)
        .to include("Over one year to Dec 21, 2026, LONG returned −20.00% and OLD +50.00%, dividends included. Over ten years: LONG −60.00%, OLD +200.00%.")
    end

    it "leaves out the ten years that one of the two lacks", :aggregate_failures do
      get "/compare/nvda-vs-amd"

      expect(html.at_css("main").text).to include("Over one year to Dec 21, 2026, NVDA returned")
      expect(html.at_css("main").text).not_to include("Over ten years")
    end
  end

  describe "the way to other comparisons" do
    let(:links) { html.xpath("//h2[.='Other comparisons']/following-sibling::ul//a").to_h { |link| [link.text, link["href"]] } }

    it "leads to the popular pairs of either, and to a choice with one of them", :aggregate_failures do
      %w[AVGO BAC].each { |symbol| seed_closes(create(:stock, symbol: symbol), from: Date.new(2026, 12, 1), to: Date.new(2026, 12, 21)) }
      get "/compare/jpm-vs-nvda"
      expect(links).to eq("NVDA vs AMD" => "/compare/nvda-vs-amd", "JPM vs BAC" => "/compare/jpm-vs-bac", "NVDA vs AVGO" => "/compare/nvda-vs-avgo",
                          "Compare JPM with another stock or ETF" => "/compare?first=JPM", "Compare NVDA with another stock or ETF" => "/compare?first=NVDA")

      get links["Compare NVDA with another stock or ETF"]
      expect(response.parsed_body.css("option[selected]").pluck("value")).to eq(["NVDA"])
    end
  end

  describe "a stock with less than a year of prices" do
    before { seed_closes(create(:stock, symbol: "NEW"), from: Date.new(2026, 6, 1), to: Date.new(2026, 12, 21)) }

    it "answers with the table alone" do
      get "/compare/new-vs-nvda"

      expect(html.at_css("main").text).not_to include("Over one year")
    end

    it "blanks the 52-week distance in both columns and says why", :aggregate_failures do
      get "/compare/new-vs-nvda"

      expect(html.css("tbody tr").last.css("td").map { |cell| cell.text.strip }).to eq(%w[— —])
      expect(html.text).to include("Our prices for NEW do not cover the whole 52 weeks to Dec 21, 2026")
    end
  end

  describe "pairs that do not exist" do
    before do
      [create(:stock, symbol: "AIR.PA", currency: "EUR"), create(:etf, symbol: "CSPX.L", currency: "USD"),
       create(:crypto, symbol: "BTC-USD"), create(:index, symbol: "^GSPC")]
        .each { |asset| seed_closes(asset, from: Date.new(2026, 12, 1), to: Date.new(2026, 12, 21)) }
    end

    %w[nvda-vs-zzzz nvda-vs-nvda nvda-vs-air.pa cspx.l-vs-nvda btc-usd-vs-nvda nvda nvda-vs-amd-vs-msft].each do |pair|
      it "answers /compare/#{pair} with a 404" do
        get "/compare/#{pair}"

        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe "the index" do
    let(:scores) { html.css(".pair-score") }

    it "lists the popular pairs whose assets we follow, by the name of their page", :aggregate_failures do
      get "/compare"

      expect(scores.css("a").map { |link| [link["href"], link.text.squish] }).to eq([["/compare/nvda-vs-amd", "NVDA vs AMD"]])
    end

    it "gives what each returned over a year, as the page of the pair does", :aggregate_failures do
      { "KO" => ["Coca-Cola", [50.0, 60.0]], "PEP" => ["PepsiCo", [80.0, 76.0]] }.each do |symbol, (name, closes)|
        seed_asset_values(create(:stock, symbol: symbol, name: name), [Date.new(2025, 12, 22), Date.new(2026, 12, 21)]) { |_date, i| { close: closes[i] } }
      end
      get "/fr/compare"

      expect(scores.last.css(".pair-score-side").map { |side| side.text.squish }).to eq(["KO Coca-Cola +20,0 %", "PEP PepsiCo −5,0 %"])
      expect(html.at_css("main").text).to include("Rendement de chacun sur un an, dividendes compris, jusqu'à la clôture du 21 décembre 2026.")
      get "/fr/compare/ko-vs-pep"
      expect(response.parsed_body.at_css("h1 ~ p.mt-3").text.squish).to eq("Sur un an, jusqu'au 21 décembre 2026, KO affiche +20,00 % et PEP −5,00 %, dividendes compris.")
    end

    it "offers the two choices alone while no pair has prices", :aggregate_failures do
      Assets::Value.delete_all
      Asset.update_all(current_price_date: nil)
      get "/compare"

      expect(html.css("main select").pluck("name")).to eq(%w[first second])
      expect(html.at_css("main").text).not_to include("Popular comparisons")
    end

    it "sends a chosen pair to its address" do
      get "/compare", params: { first: "AMD", second: "NVDA" }

      expect(response).to redirect_to("/compare/nvda-vs-amd")
    end

    [%w[EUR/USD NVDA], %w[NVDA EUR/USD], %w[A?B#C NVDA]].each do |first, second|
      it "answers #{first} and #{second} with a 404" do
        get "/compare", params: { first: first, second: second }
        follow_redirect! if response.redirect?

        expect(response).to have_http_status(:not_found)
      end
    end

    it "sends a symbol that has since changed to the address of its successor" do
      get "/compare", params: { first: "BK", second: "NVDA" }
      2.times { follow_redirect! }

      expect(request.path).to eq("/compare/bny-vs-nvda")
    end

    it "explains why two stocks that never traded at the same time have no page", :aggregate_failures do
      seed_closes(create(:stock, symbol: "OLD"), from: Date.new(2019, 1, 2), to: Date.new(2019, 12, 30))

      get "/compare", params: { first: "OLD", second: "NVDA" }

      expect(response).to have_http_status(:ok)
      expect(html.text).to include("We have no session with prices for both OLD and NVDA")
      expect(html.css("option[selected]").pluck("value")).to eq(%w[OLD NVDA])
    end

    it "asks again for the same stock twice", :aggregate_failures do
      get "/compare", params: { first: "AMD", second: "AMD" }

      expect(response).to have_http_status(:ok)
      expect(html.text).to include("Choose two different stocks or ETFs.")
    end

    it "is linked from the footer" do
      get "/compare"

      expect(html.at_css(%(footer a[href="/compare"])).text).to eq("Compare")
    end
  end
end
