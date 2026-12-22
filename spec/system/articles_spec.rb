# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Articles" do
  before do
    driven_by(:rack_test)
  end

  it "reaches the articles from the navbar" do
    visit root_path

    expect(page).to have_link("Articles", href: articles_path)
  end

  describe "article index" do
    it "groups the articles by topic with a jump link to each topic" do
      visit articles_path

      expect(page).to have_css("h2.articles-section-title", text: "Technical analysis")
      expect(page).to have_link("Technical analysis", href: "#technical-analysis")
    end

    it "links each card title to its article" do
      visit articles_path
      click_link "RSI Indicator: How to Use the Relative Strength Index"

      expect(page).to have_css("h1", text: "RSI Indicator Explained")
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

    def rows(table) = table.all("tbody tr").map { |row| row.all("th, td").map(&:text).join(" | ") }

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
end
