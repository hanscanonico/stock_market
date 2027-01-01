# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Articles" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test)
  end

  def headings(table) = table.all("thead tr:last-child th").map { |cell| cell.text.delete("\u00AD") }.first(2)
  def rows(table) = table.all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }

  it "reaches the articles from the navbar" do
    visit root_path

    expect(page).to have_link("Guides", href: articles_path)
  end

  describe "article index" do
    it "groups the articles by topic with a jump link to each topic", :aggregate_failures do
      visit articles_path

      expect(page).to have_text("#{Article.all.size} plain-English guides")
      expect(page).to have_css("h2", text: "Technical analysis")
      expect(page).to have_link("Technical analysis", href: "#technical-analysis")
    end

    it "says of each guide what it is about and how long it takes" do
      visit "/fr/articles"

      expect(find("li", text: "mode d'emploi complet"))
        .to have_text("#{Article.find('rsi-indicator').reading_minutes(:fr)} min").and have_text("Calcul du RSI, sens du surachat")
    end

    it "links each title to its article" do
      visit articles_path
      click_link "RSI Indicator: How to Use the Relative Strength Index"

      expect(page).to have_css("h1", text: "RSI Indicator Explained")
    end

    it "leads a visitor from the guide to the RSI to the stocks below 30", :aggregate_failures do
      visit "/articles/rsi-indicator"
      expect(page).to have_link("above 70", href: "/screeners/overbought-stocks")

      click_link "See the oversold stocks"
      expect(page).to have_css("h1", text: "Oversold stocks: RSI below 30")
    end
  end

  describe "article page" do
    let(:sp500) { create(:index, symbol: "^SP500TR", name: "S&P 500 with dividends reinvested") }

    before do
      dates = (Date.current.years_ago(2)..Date.current).select(&:on_weekday?)
      seed_asset_values(sp500, dates) { |_date, i| { close: 1_000.0 + i } }
    end

    it "puts the key takeaways and a table of contents above the body" do
      visit article_path("sp-500-historical-returns")

      expect(page).to have_css(".article-header + .article-content .article-takeaways")
      expect(page).to have_link("What the S&P 500 is", href: "#what-the-s-p-500-is")
    end

    it "computes live tables from the price history" do
      visit article_path("sp-500-historical-returns")

      expect(page).to have_css("figure.article-data table.article-table", text: "S&P 500 with dividends reinvested")
    end

    context "with the VIX and the S&P 500 at the same level for two years" do
      before do
        dates = (Date.current.prev_year.beginning_of_year..Date.current).select(&:on_weekday?)
        { "^VIX" => 20, "^GSPC" => 5_000 }.each do |symbol, close|
          seed_asset_values(create(:index, symbol: symbol), dates) { { close: close } }
        end
      end

      it "sets the VIX of each year beside the volatility that followed, in both languages", :aggregate_failures do
        year = Date.current.year - 1
        { article_path("vix-volatility-index") => ["Average VIX", "the VIX has averaged 20.0", "#{year} 20.0 0.0 20.00"],
          "/fr/articles/indice-vix-volatilite" => ["VIX moyen", "en moyenne à 20,0", "#{year} 20,0 0,0 20,00"] }.each do |path, (heading, summary, row)|
          visit path

          within(find("th", text: heading).ancestor("figure")) do
            expect(page).to have_text(summary).and have_text(/100\s?%/)
            expect(find("tbody tr:last-child").all("th, td").map(&:text).join(" ")).to eq(row)
          end
        end
      end
    end

    context "with a flat year, then one that starts at 80, falls to 50, reaches 200 and ends at 120" do
      before do
        closes = { "2023-01-01" => 80, "2023-03-15" => 50, "2023-06-15" => 200, "2023-12-31" => 120, "2024-01-02" => 10 }
        sp500.asset_values.delete_all
        [sp500, create(:index, symbol: "^FCHI", name: "CAC 40", currency: "EUR")].each do |index|
          seed_asset_values(index, Date.new(2022, 1, 1)..Date.new(2024, 1, 2)) do |date, _i|
            { close: closes.fetch(date.to_s, 100) }
          end
        end
      end

      it "gives what the same yearly sum became for each moment of purchase, in both languages", :aggregate_failures do
        visit article_path("time-in-the-market-vs-timing-the-market")
        within(find("th", text: "Bought").ancestor("figure")) do
          expect(all("thead th").map(&:text)).to eq(["Bought", "S&P 500 with dividends reinvested", "CAC 40"])
          expect(rows(find("table"))).to eq(["Paid in | $2,400 | €2,400", "Lowest close | $4,320 | €4,320", "First session | $3,240 | €3,240",
                                             "Every month | $2,910 | €2,910", "Highest close | $2,160 | €2,160"])
          expect(page).to have_text("CAC 40: €1,200 a year from 2022 to 2023, valued at the last close of 2023.")
        end

        visit "/fr/articles/rater-les-meilleurs-jours-en-bourse"
        within(find("th", text: "Achat").ancestor("figure")) do
          expect(all("thead th").map(&:text).first(2)).to eq(["Achat", "CAC 40"])
          expect(rows(find("table")).last).to eq("Au plus haut | 2 160 € | 2 160 $")
        end
      end
    end

    context "with sixteen months of prices that double in the ninth, or for the CAC 40 in the fifteenth" do
      before do
        sp500.asset_values.delete_all
        months = Array.new(16) { |i| Date.new(2019, 11, 1) >> i }
        [[sp500, 8], [create(:index, symbol: "^FCHI", name: "CAC 40"), 14]].each do |index, doubled|
          seed_asset_values(index, months) { |_date, i| { close: i < doubled ? 100 : 200 } }
        end
      end

      it "gives how often a lump sum was ahead by decade of start, in both languages", :aggregate_failures do
        visit article_path("lump-sum-vs-dollar-cost-averaging")
        within(find("th", text: "Started in").ancestor("figure")) do
          expect(all("thead th").map(&:text)).to eq(["Started in", "S&P 500 with dividends reinvested", "CAC 40"])
          expect(rows(find("table"))).to eq(["2019 | 100% | 0%", "2020 | 100% | 50%", "All starts | 100% | 25%", "Starts counted | 4 | 4",
                                             "Median lead | +45.8% | 0.0%"])
          expect(page).to have_text("CAC 40: starts from November 2019 to February 2020.")
        end

        visit "/fr/articles/investir-en-une-fois-ou-dca"
        within(find("figcaption", text: "départs de novembre 2019 à février 2020", match: :first).ancestor("figure")) do
          expect(all("thead th").map(&:text).first(2)).to eq(["Départs", "CAC 40"])
          expect(rows(find("table")).third).to eq("Tous les départs | 25 % | 100 %")
        end
      end
    end

    context "with stocks that double in 2019, fall back in 2020 and stay there, beside flat bonds" do
      before do
        months = Array.new(62) { |i| (Date.new(2018, 12, 1) >> i).end_of_month }
        seed_asset_values(create(:etf, symbol: "SPY"), months) { |date, _i| { close: date.year == 2019 ? 200 : 100 } }
        seed_asset_values(create(:etf, symbol: "AGG"), months) { |_date, _i| { close: 100 } }
      end

      it "compares a yearly rebalanced mix with one left alone, in both languages", :aggregate_failures do
        visit article_path("portfolio-rebalancing")
        within(find("th", text: "Return per year, %").ancestor("figure")) do
          expect(headings(find("table"))).to eq(["Rebalanced", "Left alone"])
          expect(rows(find("table"))).to eq(["2019 | 2.3 | 0.0 | 30.0 | 37.5"])
          expect(page).to have_text("60% SPY and 40% AGG").and have_text("held to the last close of 2023")
        end
        expect(page).to have_text("The mix left alone returned more in 0 of the 1 starts, and its worst fall was deeper in 1 of them. " \
                                  "Started in 2019 and never touched, it held 60% stocks at the end of 2023.")

        visit "/fr/articles/reequilibrer-son-portefeuille"
        expect(rows(find("th", text: "Rendement par an").ancestor("table"))).to eq(["2019 | 2,3 | 0,0 | 30,0 | 37,5"])
      end

      it "compares stocks alone with a tenth in gold, in both languages", :aggregate_failures do
        Asset.find_by!(symbol: "AGG").update!(symbol: "GLD")
        visit article_path("gold-vs-stocks")
        within(find("th", text: "Worst fall, %").ancestor("figure")) do
          expect(headings(find("table"))).to eq(["Stocks only", "10% gold"])
          expect(rows(find("table"))).to eq(["2019 | 0.0 | 0.9 | 50.0 | 45.0"])
          expect(page).to have_text("90% SPY and 10% GLD").and have_text("held to the last close of 2023")
        end
        expect(page).to have_text("With 10% in gold, the worst fall was smaller in 1 of the 1 starts, and the return was higher in 1 of them.")

        visit "/fr/articles/or-vs-actions"
        expect(rows(find("th", text: "Pire baisse").ancestor("table"))).to eq(["2019 | 0,0 | 0,9 | 50,0 | 45,0"])
      end
    end

    it "leaves out the table of yearly purchases without a full year of prices", :aggregate_failures do
      sp500.asset_values.where(date: ...6.months.ago.to_date).delete_all
      visit article_path("time-in-the-market-vs-timing-the-market")

      expect(page).to have_css("h2", text: "What if you bought at the worst moment every year?")
      expect(page).to have_no_css("th", text: "Bought")
    end

    context "with two falls of the S&P 500 and the CAC 40 late in 2024" do
      before do
        sessions = (Date.new(2024, 10, 1)..).lazy.select(&:on_weekday?).first(60)
        closes = Array.new(30) { |i| 100 + (i % 2) } + [80] + ([88] * 20) + [60] + ([66] * 8)
        { "^GSPC" => "S&P 500", "^FCHI" => "CAC 40" }.each do |symbol, name|
          seed_asset_values(create(:index, symbol: symbol, name: name), sessions) { |_date, i| { close: closes[i] } }
        end
      end

      def tables = all(".article-table-wrap[role=region]").map { |table| table.all("tbody tr").map { |row| row.text.squish } }

      it "gives the last RSI of each market, and what followed each close below 30", :aggregate_failures do
        visit article_path("rsi-indicator")
        states, signals = tables

        expect(states).to eq(["S&P 500 22.4 Below 30 Dec 23, 2024"])
        expect(signals).to eq(["Dec 11, 2024 at 60 — —", "Nov 12, 2024 at 80 +10.0 —"])
      end

      it "leaves the list out for a market that has not closed below 30", :aggregate_failures do
        Asset.find_by(symbol: "^GSPC").asset_values.where(date: Date.new(2024, 11, 12)..).delete_all
        visit article_path("rsi-indicator")

        expect(tables).to match([[/\AS&P 500 \d\d\.\d —\z/]])
      end

      it "adds the CAC 40 in French", :aggregate_failures do
        visit "/fr/articles/indicateur-rsi"
        states, *signals = tables

        expect(states).to eq(["CAC 40 22,4 Sous 30 23/12/2024", "S&P 500 22,4 Sous 30 23/12/2024"])
        expect(signals).to eq([["11/12/2024 à 60 — —", "12/11/2024 à 80 +10,0 —"]] * 2)
      end
    end

    context "with a year of the S&P 500 after days at two levels of the 10-year yield" do
      before do
        dates = Array.new(14) { |month| Date.new(2001, 1, 2) >> month }
        { "^TNX" => [4, 5.2, *([6] * 11), 5.01], "^GSPC" => [100, 100, *([50] * 10), 90, 120] }.each do |symbol, closes|
          seed_asset_values(create(:index, symbol: symbol), dates) { |_date, i| { close: closes[i] } }
        end
      end

      it "sets the year that followed beside each level, in both languages", :aggregate_failures do
        { article_path("interest-rates-and-the-stock-market") =>
            ["On February 2, 2002, the 10-year yield closed at 5.01%. After past days at this level (5% to 6%), the S&P 500 was higher a year later 100% " \
             "of the time, and its median change was +20.0%. After any day since 2001: 50% and +5.0%.",
             ["Under 2% 0% — —", "4% to 5% 7% 0% −10.0%", "5% to 6% Latest close 14% 100% +20.0%", "6% to 8% 79% — —", "8% or more 0% — —"]],
          "/fr/articles/taux-d-interet-et-bourse" =>
            ["Le 2 février 2002, le taux à 10 ans américain a clôturé à 5,01 %. Après les jours passés à ce niveau (5 à 6 %), le S&P 500 était plus haut " \
             "un an plus tard dans 100 % des cas, avec une variation médiane de +20,0 %. Après un jour quelconque depuis 2001 : 50 % et +5,0 %.",
             ["Sous 2 % 0 % — —", "4 à 5 % 7 % 0 % −10,0 %", "5 à 6 % Dernière clôture 14 % 100 % +20,0 %", "6 à 8 % 79 % — —", "8 % ou plus 0 % — —"]] }
          .each do |path, (summary, rows)|
            visit path

            within(first("figure", text: summary, normalize_ws: true)) do
              expect(all("tbody tr").map { |row| row.text.squish }).to include(*rows).and have_attributes(size: 7)
            end
          end
      end

      it "leaves the sentence out at a level no year has followed yet", :aggregate_failures do
        create(:stock_value, asset: Asset.find_by(symbol: "^TNX"), date: Date.new(2002, 3, 2), close: 8.5)
        visit article_path("interest-rates-and-the-stock-market")

        within(first("figure", text: "8% or more Latest close", normalize_ws: true)) do
          expect(page).to have_css("tbody tr", count: 7)
          expect(page).to have_no_css(".article-data-summary")
        end
      end
    end

    it "links the instruments it names and the related articles" do
      visit article_path("sp-500-historical-returns")

      within(".article-instruments") { expect(page).to have_link(href: instrument_path("^SP500TR")) }
      within(".article-related") { expect(page).to have_link("Stock Market Crashes: History and Recovery Times") }
    end

    it "switches to the French article from the footer" do
      visit article_path("sp-500-historical-returns")
      click_link "Version française"

      expect(page).to have_current_path("/fr/articles/performance-sp500-historique")
      expect(page).to have_link("← Retour aux articles", href: "/fr/articles")
    end
  end

  context "with a gold fund that gains 20% in a year, then loses 30% and regains it in the next" do
    before do
      closes = [100, *[110] * 11, 120, *[84] * 11, 126, 113.4]
      seed_asset_values(create(:etf, symbol: "GLD", name: "Gold fund"), closes.each_index.map { |i| Date.new(2018, 12, 31) >> i }) do |_date, i|
        { close: closes[i] }
      end
    end

    it "draws each year above the list of years, in both languages", :aggregate_failures do
      visit article_path("gold-vs-stocks")

      expect(small_chart).to eq(
        label: "Gold fund: annual returns", legend: ["2021 (YTD) · −10.0%"], scale: ["−10%", "0%", "+10%", "+20%"], names: ["2020"],
        readings: [["2019 · +20.0%"], ["2020 · +5.0%"], ["2021 (YTD) · −10.0%"]]
      )

      visit "/fr/articles/or-vs-actions"
      expect(small_chart).to include(label: "Gold fund\u00A0: performances annuelles", legend: ["2021 (en cours) · −10,0 %"])
    end

    it "draws the falls above their table" do
      visit article_path("gold-vs-stocks")
      falls = small_chart(1)

      expect(falls).to include(
        label: "Gold fund: how far below its last high, month by month. Deepest: 30.0%, on Jan 31, 2020.", legend: ["a fall of 20%"],
        readings: start_with("Jan 31, 2019 · at a high").and(end_with("Jan 31, 2021 · 10.0% below the high"))
      )
    end
  end

  it "shows how long the S&P 500 took to double by decade of start, in both languages", :aggregate_failures do
    months = Array.new(24) { |i| Date.new(2018, 12, 1) >> i }
    index = create(:index, symbol: "^SP500TR", name: "S&P 500 with dividends reinvested")
    seed_asset_values(index, months) { |date, i| { close: { 13 => 200, 23 => 121 }.fetch(i, date.year < 2020 ? 100 : 150) } }

    visit article_path("compound-interest-investing")
    table = find("th", text: "Years to double").ancestor("table")
    expect(rows(table)).to eq(["2018–2019 | 0.1 | 0.6 | 1.1 | 0", "2020 | — | — | — | 11", "All starts | 0.1 | 1.0 | 1.1 | 11"])
    expect(page).to have_text("the index returned 10.4% a year, for which the rule of 72 gives 6.9 years. The typical start took 1.0 years.")

    visit "/fr/articles/interets-composes-investissement"
    table = find("th", text: "Années pour doubler").ancestor("table")
    expect(rows(table).last).to eq("Tous | 0,1 | 1,0 | 1,1 | 11")
    expect(page).to have_text("Le départ typique a mis 1,0 ans.")
  end

  it "shows what followed a close outside the Bollinger Bands, in both languages", :aggregate_failures do
    sessions = (Date.new(1989, 11, 1)..).lazy.select(&:on_weekday?).first(230)
    seed_asset_values(create(:index, symbol: "^GSPC", name: "S&P 500"), sessions) do |_date, i|
      { close: { 60 => 90, 100 => 110, 120 => 101 }.fetch(i, 100 + (i % 2)) }
    end

    visit article_path("bollinger-bands")
    table = find("th", text: "Higher after 20 days").ancestor("table")
    expect(rows(table)).to eq(["Every session | 127 | 0.0% | 2% | 0.0%", "Below the lower band | 1 | +11.1% | 100% | +12.2%",
                               "Above the upper band | 1 | −8.2% | 0% | −9.1%"])
    expect(page).to have_text("S&P 500, closes from January 1, 1990 to")

    visit "/fr/articles/bandes-de-bollinger"
    table = find("th", text: "En hausse à 20 séances").ancestor("table")
    expect(rows(table).second).to eq("Sous la bande basse | 1 | +11,1 % | 100 % | +12,2 %")
  end

  it "sets US stocks beside the rest of the world for each full year, in both languages", :aggregate_failures do
    dates = [Date.new(2021, 12, 31), Date.new(2022, 12, 30), Date.new(2023, 12, 29), Date.new(2024, 6, 3)]
    { "SPY" => [100, 110, 99, 120], "EFA" => [100, 120, 90, 130] }.each do |symbol, closes|
      seed_asset_values(create(:etf, symbol: symbol), dates) { |_date, i| { close: closes[i] } }
    end

    visit article_path("msci-world-vs-sp-500")
    table = find("th", text: "Rest of the world, %").ancestor("table")
    expect(rows(table)).to eq(["2023 | −10.0 | −25.0 | US", "2022 | +10.0 | +20.0 | Rest"])
    expect(page).to have_text("The rest of the developed world was ahead in 1 of the 2 full years since 2022.")

    visit "/fr/articles/#{Article.find('msci-world-vs-sp-500').slug(:fr)}"
    table = find("th", text: "Reste du monde").ancestor("table")
    expect(rows(table).first).to eq("2023 | −10,0 | −25,0 | É.-U.")
  end

  it "sets the S&P 500 beside its equal-weight version, in both languages", :aggregate_failures do
    dates = [Date.new(2021, 12, 31), Date.new(2022, 12, 30), Date.new(2023, 12, 29)]
    { "SPY" => [100, 80, 100], "RSP" => [100, 90, 99] }.each do |symbol, closes|
      seed_asset_values(create(:etf, symbol: symbol), dates) { |_date, i| { close: closes[i] } }
    end

    visit article_path("stock-market-indexes-explained")
    table = find("th", text: "Equal weight, %").ancestor("table")
    expect(rows(table)).to eq(["2023 | +25.0 | +10.0 | S&P 500", "2022 | −20.0 | −10.0 | Equal weight"])
    expect(page).to have_text("The equal-weight fund was ahead in 1 of the 2 full years since 2022.")
      .and have_text("S&P 500: SPY, a fund that weighs companies by size. Equal weight: RSP, a fund on the S&P 500 Equal Weight Index")

    visit "/fr/articles/#{Article.find('stock-market-indexes-explained').slug(:fr)}"
    table = find("th", text: "Équipondéré, en %").ancestor("table")
    expect(rows(table).last).to eq("2022 | −20,0 | −10,0 | Équipondéré")
    expect(page).to have_text(/S&P 500\W+SPY\b.*quipondéré\W+RSP\b/)
  end

  it "sets TQQQ beside three times QQQ, in both languages", :aggregate_failures do
    dates = [Date.new(2021, 12, 31), Date.new(2022, 12, 30), Date.new(2023, 12, 29)]
    { "QQQ" => [100, 80, 100], "TQQQ" => [100, 50, 80] }.each do |symbol, closes|
      seed_asset_values(create(:etf, symbol: symbol), dates) { |_date, i| { close: closes[i] } }
    end

    visit article_path("nasdaq-100-historical-returns")
    table = find("th", text: "Three times, %").ancestor("table")
    expect(rows(table)).to eq(["2023 | +25.0 | +75.0 | +60.0", "2022 | −20.0 | −60.0 | −50.0"])
    expect(table.all("thead th").map(&:text)).to eq(["Year", "QQQ, %", "Three times, %", "TQQQ, %"])
    expect(page).to have_text("TQQQ ended below three times QQQ in 1 of the 2 full years since 2022.")

    visit "/fr/articles/#{Article.find('nasdaq-100-historical-returns').slug(:fr)}"
    table = find("th", text: "Triple, en %").ancestor("table")
    expect(rows(table).last).to eq("2022 | −20,0 | −60,0 | −50,0")
    expect(page).to have_text("TQQQ a terminé sous le triple de QQQ dans 1 des 2 années complètes depuis 2022.")
  end

  it "moves the Nasdaq 100's whole years to the new year once its last close is in, in both languages",
     :aggregate_failures do
    travel_to Time.zone.local(2027, 1, 2, 9)
    assets = { "^NDX" => 10, "^GSPC" => 5, "QQQ" => 12 }.to_h do |symbol, rate|
      asset = create(symbol == "QQQ" ? :etf : :index, symbol: symbol)
      seed_december_closes(asset, 1995..2025, rate: rate)
      [symbol, asset]
    end
    visit article_path("nasdaq-100-historical-returns")
    expect(page).to have_text("To the end of 2025, the Nasdaq 100 returned about 10.0% a year over 10 years")

    assets.each_value { seed_last_close(it, change: 10) }
    visit article_path("nasdaq-100-historical-returns")
    expect(page).to have_text("To the end of 2026, the Nasdaq 100 returned about 10.0% a year over 10 years")
      .and have_text("Updated December 31, 2026")

    visit "/fr/articles/#{Article.find('nasdaq-100-historical-returns').slug(:fr)}"
    expect(page).to have_text("Jusqu'à fin 2026, le rendement du Nasdaq 100 a été d'environ 10,0 % par an sur 10 ans")
  end

  it "counts what followed an ADX above 25 on each market, in both languages", :aggregate_failures do
    seed_crosses(create(:index, symbol: "^GSPC", name: "S&P 500"))
    last_day = seed_crosses(create(:crypto, symbol: "BTC-USD", name: "Bitcoin"), from: Date.new(2015, 1, 2)).last

    visit article_path("adx-indicator")
    table = find("th", text: "+DI on top, %").ancestor("table")
    expect(table.all("thead th").map(&:text)).to eq(["Market", "+DI on top, %", "−DI on top, %", "Any day, %"])
    expect(rows(table).map(&:squish)).to eq(["S&P 500 since 1990 | 0 1 cross | 100 1 cross | 16",
                                             "Bitcoin since 2015 | 0 1 cross | 100 1 cross | 16"])
    expect(table.ancestor("figure")).to have_css("figcaption", text: "Daily prices through #{I18n.l(last_day, format: :long)}")

    visit "/fr/articles/#{Article.find('adx-indicator').slug(:fr)}"
    table = find("th", text: "+DI dominant, en %").ancestor("table")
    expect(rows(table).last.squish).to eq("Bitcoin depuis 2015 | 0 1 passage | 100 1 passage | 16")
  end

  it "counts what followed a stochastic beyond 80 and 20, in both languages", :aggregate_failures do
    seed_crosses(create(:index, symbol: "^FCHI", name: "CAC 40"))

    visit article_path("stochastic-oscillator")
    table = find("th", text: "Rise above 80, %").ancestor("table")
    expect(table.all("thead th").map(&:text)).to eq(["Market", "Rise above 80, %", "Fall below 20, %", "Any day, %"])
    expect(rows(table).map(&:squish)).to eq(["CAC 40 since 1990 | 50 2 crosses | 0 2 crosses | 15"])
    expect(table.ancestor("figure")).to have_css("figcaption", text: "slow %K (14, 3) rose above 80 or fell below 20")

    visit "/fr/articles/#{Article.find('stochastic-oscillator').slug(:fr)}"
    table = find("th", text: "Passage sous 20, en %").ancestor("table")
    expect(rows(table).map(&:squish)).to eq(["CAC 40 depuis 1990 | 50 2 passages | 0 2 passages | 15"])
  end

  it "leaves the tables of what followed out of the guides without prices", :aggregate_failures do
    visit article_path("adx-indicator")
    expect(page).to have_css("h2", text: "What happened after ADX rose above 25?").and have_no_css(".article-data")

    visit article_path("stochastic-oscillator")
    expect(page).to have_css("h2", text: "What happened after it passed 80 or 20?").and have_no_css(".article-data")
  end

  describe "guide to dividends" do
    before do
      months = Array.new(20) { |i| Date.new(2017, 11, 1) >> i }
      index = create(:index, symbol: "^SP500TR", name: "S&P 500 with dividends reinvested")
      seed_asset_values(index, months) { |_date, i| { close: { 0 => 90, 4 => 70, 14 => 60 }.fetch(i, 100) } }
      seed_asset_values(create(:etf, symbol: "VYM"), months) { |_date, i| { close: { 4 => 60.4, 14 => 105 }.fetch(i, 100) } }
      seed_asset_values(create(:etf, symbol: "JEPI"), months.last(8)) { |_date, i| { close: i == 2 ? 80 : 100 } }
    end

    it "shows what each fund did in the index's large falls, in both languages", :aggregate_failures do
      visit article_path("dividend-investing")
      within(find("th", text: "Change from the high to the low, %").ancestor("figure")) do
        expect(all("thead tr:last-child th").map(&:text)).to eq(["2018", "2018–2019"])
        expect(rows(find("table"))).to eq(["Index | −30 | −40", "VYM | −40 | +5", "JEPI | — | −20"])
        expect(page).to have_text("Index: S&P 500 with dividends reinvested. Each time it closed 15% or more below its previous record")
          .and have_text("on daily closes through June 1, 2019")
      end

      visit "/fr/articles/investir-dans-les-dividendes"
      table = find("th", text: "Variation du sommet au creux").ancestor("table")
      expect(rows(table)).to eq(["Indice | −30 | −40", "VYM | −40 | +5", "JEPI | — | −20"])
    end
  end

  describe "guide to technical analysis" do
    let(:friday) { Date.new(2025, 7, 11) }
    let(:sunday) { Date.new(2025, 7, 13) }

    before { seed_asset_values(create(:crypto, symbol: "BTC-USD", name: "Bitcoin"), [friday, sunday]) { { close: 80 } } }

    it "dates each close, in both languages", :aggregate_failures do
      seed_asset_values(create(:stock, symbol: "AAPL", name: "Apple"), [friday]) { { close: 50 } }

      visit article_path("technical-analysis-for-beginners")
      expect(rows(find("figure.article-data"))).to match([start_with("Apple | $50.00 Close Jul 11, 2025 | "), start_with("Bitcoin | $80.00 Close Jul 13, 2025 | ")])
      expect(page).to have_text("The others are daily closes as of July 13, 2025.")

      visit "/fr/articles/analyse-technique-debutant"
      expect(rows(find("figure.article-data")).first).to start_with("Apple | 50,00 $ Clôture 11 juil. 2025 | ")
    end
  end

  describe "guide to the golden cross" do
    let(:sessions) { (Date.new(2024, 1, 1)..).lazy.select(&:on_weekday?).first(400) }

    before do
      closes = ([100] * 210) + ([110] * 60) + ([120] * 30) + ([50] * 60) + ([55] * 40)
      { "^GSPC" => "S&P 500", "^FCHI" => "CAC 40" }.each do |symbol, name|
        seed_asset_values(create(:index, symbol: symbol, name: name), sessions) { |_date, i| { close: closes[i] } }
      end
    end

    it "shows where each market stands and every cross with what followed", :aggregate_failures do
      visit article_path("golden-cross-death-cross")
      states, crosses = all("figure.article-data").to_a

      expect(rows(states)).to eq(["S&P 500 | Death Mar 10, 2025 | −34.1%"])
      expect(rows(crosses)).to eq(["Mar 10, 2025 Death at 50 | +10.0 | — | —", "Oct 21, 2024 Golden at 110 | +9.1 | −54.5 | —"])
      expect(crosses).to have_text("crosses since 2000, on daily closes through July 11, 2025")
        .and have_text("63, 126, and 252 trading days later")
    end

    it "adds the CAC 40 in French, first among the markets", :aggregate_failures do
      visit "/fr/articles/golden-cross-et-death-cross"
      states, sp500, *, cac40 = all("figure.article-data").to_a

      expect(rows(states)).to eq(["CAC 40 | Death 10/03/2025 | −34,1 %", "S&P 500 | Death 10/03/2025 | −34,1 %"])
      expect(rows(cac40)).to eq(["10/03/2025 Death à 50 | +10,0 | — | —", "21/10/2024 Golden à 110 | +9,1 | −54,5 | —"])
      expect(sp500).to have_text("S&P 500 : croisements depuis 2000")
      expect(cac40).to have_text("CAC 40 : croisements depuis 2010").and have_text("63, 126 et 252 séances plus tard")
    end
  end

  describe "forex guide" do
    before do
      sessions = (Date.new(2010, 1, 1)..Date.new(2010, 4, 30)).select(&:on_weekday?).first(66)
      { "EURUSD=X" => %w[EUR USD], "AUDJPY=X" => %w[AUD JPY] }.each do |symbol, (base, quote)|
        exchange = create(:assets_foreign_exchange, base_currency: base, quote_currency: quote)
        pair = create(:asset, symbol: symbol, assetable: exchange)
        # Down 1.7% for one session: half the margin at 30:1, a third of it at 20:1.
        seed_asset_values(pair, sessions) { |_date, i| { close: i == 10 ? 98.3 : 100 } }
      end
    end

    it "counts the leveraged positions that lost half their margin, in both languages", :aggregate_failures do
      { "/articles/forex-for-beginners" => ["5 sessions", ["EUR/USD at 30:1 | 5% | 12% | 50%", "AUD/JPY at 20:1 | 0% | 0% | 0%"], "since 2010"],
        "/fr/articles/forex-debutant" => ["5 séances", ["EUR/USD à 30:1 | 5 % | 12 % | 50 %", "AUD/JPY à 20:1 | 0 % | 0 % | 0 %"], "depuis 2010"] }
        .each do |path, (heading, lines, since)|
        visit path
        figure = find("th", text: heading, match: :first).ancestor("figure")

        expect(rows(figure.find("table"))).to eq(lines)
        expect(figure).to have_css("figcaption", text: since)
      end
    end
  end

  describe "backtest guide" do
    before do
      dates = (Date.new(2008, 6, 2)..Date.new(2010, 12, 31)).select(&:on_weekday?)
      cut = dates.index { |date| date.year == 2010 }
      # Down until the cut, up since: the rules that stayed out win, then lose.
      seed_asset_values(create(:index, symbol: "^SP500TR"), dates) do |_date, i|
        { close: 1_000 * (0.999**[i, cut].min) * (1.001**[i - cut, 0].max) }
      end
      seed_asset_values(create(:interest_rate, symbol: "^IRX"), dates) { { close: 3.65 } }
    end

    it "tests the rules before and after a date, and links to the tool", :aggregate_failures do
      visit "/articles/how-to-backtest-a-trading-strategy"
      rules, splits = all("figure.article-data").to_a

      expect(rules.all("thead th").map(&:text)).to eq(["Rule", "2009–2009", "Since 2010", "Deepest fall"])
      expect(rows(rules).first).to match(/\AHolding the index \| −\d+\.\d% \| \+\d+\.\d% \| −\d/)
      expect(rows(rules).second).to match(/\A\S+ > \d+ days \| \+3\.7% \| \+\d{2}\.\d% \| /)
      expect(rows(rules).size).to eq(6)
      expect(rows(splits)).to eq(["2010 | 32 of 32 | 0 of 32"])
      expect(splits).to have_text("from July 27, 2009 to December 31, 2010")
      expect(page).to have_link("Backtest a strategy", href: "/alpha-arena/backtests/new")
    end

    it "is written in French too, and opens from the guide to the golden cross", :aggregate_failures do
      visit "/fr/articles/golden-cross-et-death-cross"
      click_link "backtester une stratégie"

      expect(page).to have_current_path("/fr/articles/backtester-une-strategie-de-trading")
      expect(rows(first("figure.article-data")).second).to match(/\A\S+ > \d+ jours \| \+3,7.% \| \+\d{2},\d.% \| /)
      expect(all("figure.article-data").last).to have_text("du 27 juillet 2009 au 31 décembre 2010")
    end
  end

  describe "guide to the pattern day trader rule" do
    # The second day of each market moves, by the night then the session, in percent.
    def seed(symbol, factory, night:, session:)
      seed_asset_values(create(factory, symbol: symbol), (Date.new(2025, 1, 2)..Date.new(2026, 3, 4)).select(&:on_weekday?)) do |_date, i|
        before = i.zero? ? 100.0 : 100 * (1 + (night / 100.0))
        after = i.zero? ? 100.0 : before * (1 + (session / 100.0))
        { open: i > 1 ? after : before, close: after }
      end
    end

    it "shows what the session alone gave, and opens from the page on nights and sessions", :aggregate_failures do
      seed("SPY", :etf, night: 10, session: -20)
      visit "/overnight-returns"
      click_link "Pattern Day Trader Rule: Is the $25,000 Minimum Gone?"

      expect(page).to have_current_path("/articles/pattern-day-trader-rule")
      # 304 days of two orders at 0.01% leave 94.1% of the 80.
      expect(rows(find("figure.article-data"))).to eq(["S&P 500 (SPY) since 2025 | $80 | $75 | $88"])
      expect(find("figure.article-data")).to have_text("What 100 became").and have_text("through March 4, 2026. The costs are 0.01% an order")
      expect(page).to have_link("overnight and session returns", href: "/overnight-returns")
    end

    it "is written in French too, with the CAC 40 first and in euros", :aggregate_failures do
      seed("SPY", :etf, night: 10, session: -20)
      seed("^FCHI", :index, night: 5, session: -10)
      visit "/fr/articles/analyse-technique-debutant"
      click_link "minimum de 25\u00a0000\u00a0$ pour les day traders réguliers"

      expect(page).to have_current_path("/fr/articles/regle-pattern-day-trader-25000-dollars")
      expect(rows(find("figure.article-data"))).to match([/\ACAC 40 depuis 2025 \| 90.€ \| 85.€ \| 95.€\z/, /\AS&P 500 \(SPY\) depuis 2025 \| 80.\$/])
    end

    it "leaves the table out without prices" do
      visit "/articles/pattern-day-trader-rule"

      expect(page).to have_css("h2", text: "Does day trading pay?").and have_no_css("figure.article-data")
    end
  end
end
