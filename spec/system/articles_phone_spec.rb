# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Guides on a phone", :js do
  before { accept_cookie_consent }

  # Selenium reuses one browser across examples, so the viewport must not leak.
  after { clear_emulated_width }

  def overflow = page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")

  # How many pixels of each live table are out of sight.
  def hidden_widths
    page.evaluate_script("[...document.querySelectorAll('.article-table-wrap[role=region]')].map(e => e.scrollWidth - e.clientWidth)")
  end

  it "give a thumb room for each line of the contents, and a keyboard the tables that scroll", :aggregate_failures do
    emulate_width(320)
    visit "/articles/how-to-invest-in-stocks"

    heights = page.evaluate_script("[...document.querySelectorAll('.article-toc a')].map(e => e.getBoundingClientRect().height)")
    expect(heights.min).to be >= 24
    expect(find(".article-toc li:first-child a").evaluate_script("this.offsetWidth === this.parentElement.clientWidth")).to be(true)

    table = find(".article-table-wrap")
    table.execute_script("this.focus()")
    table.send_keys(:right)
    page.document.synchronize do
      raise Capybara::ExpectationNotMet, "didn't scroll" if table.evaluate_script("this.scrollLeft").zero?
    end
  end

  it "leave most of a wide table to its figures, whatever the length of the row names", :aggregate_failures do
    emulate_width(390)

    visit "/articles/index-funds-vs-etfs-vs-mutual-funds"
    expect(page.evaluate_script(<<~JS)).to be_between(0.2, 0.35)
      (frame => frame.querySelector("tbody th").offsetWidth / frame.clientWidth)(document.querySelector(".article-table-wrap"))
    JS

    visit "/articles/compound-interest-investing"
    widths = page.evaluate_script("[...document.querySelectorAll('.article-content > .article-table-wrap .article-name-wraps')].map(e => e.offsetWidth)")
    expect(widths.min).to be >= 6 * 13

    visit "/articles/bollinger-bands"
    expect(find(".article-table-wrap", text: "Keltner").evaluate_script("this.scrollWidth - this.clientWidth")).to eq(0)
  end

  it "keep each row name on one line where the page has room" do
    visit "/articles/macd-indicator"

    expect(page.evaluate_script(<<~JS)).to be(true)
      [...document.querySelectorAll(".article-content > .article-table-wrap .article-name-wraps")].every(name => name.offsetHeight < 60)
    JS
  end

  it "show their widest tables whole on a computer and a small tablet", :aggregate_failures do
    %w[/fr/articles/investir-en-une-fois-ou-dca /fr/articles/meilleurs-indicateurs-techniques].product([1280, 641]).each do |path, width|
      emulate_width(width)
      visit path

      expect(page).to have_css(".article-content > .article-table-wrap")
      expect(page.evaluate_script(<<~JS)).to all(eq(0)), "#{path} at #{width}"
        [...document.querySelectorAll(".article-content > .article-table-wrap")].map(wrap => wrap.scrollWidth - wrap.clientWidth)
      JS
    end
  end

  it "leave a space between a table and the text after it", :aggregate_failures do
    visit "/articles/compound-interest-investing"

    expect(page).to have_css(".article-content > .article-table-wrap + p")
    expect(page.evaluate_script(<<~JS)).to all(be >= 16)
      [...document.querySelectorAll(".article-content > .article-table-wrap + p")]
        .map(text => text.getBoundingClientRect().top - text.previousElementSibling.getBoundingClientRect().bottom)
    JS
  end

  it "keep the title of a table whole while the table scrolls under it", :aggregate_failures do
    emulate_width(280)
    visit "/fr/articles/rater-les-meilleurs-jours-en-bourse"
    title = find(".article-table caption", match: :first)

    expect(title.evaluate_script("this.closest('.article-table-wrap').scrollWidth - this.closest('.article-table-wrap').clientWidth")).to be_positive
    expect(title.evaluate_script(<<~JS)).to eq([true, true])
      [0, 20].map(left => {
        const wrap = this.closest(".article-table-wrap")
        wrap.scrollLeft = left
        const [text, frame] = [this, wrap].map(element => element.getBoundingClientRect())
        return text.left >= frame.left && text.right <= frame.right
      })
    JS
  end

  it "fit a 320 px screen, even with the longest button", :aggregate_failures do
    emulate_width(320)

    %w[/articles/pattern-day-trader-rule /fr/articles/taux-d-interet-et-bourse].each do |path|
      visit path

      expect(page).to have_css(".article-cta .btn")
      expect(overflow).to eq(0), path
    end
  end

  it "show the whole table of falls on a 360 px screen, with the longer dates of French" do
    closes = [100, *[110] * 11, 120, *[84] * 11, 126]
    seed_asset_values(create(:etf, symbol: "GLD"), closes.each_index.map { |i| Date.new(2018, 12, 31) >> i }) { |_date, i| { close: closes[i] } }
    emulate_width(360)
    visit "/fr/articles/or-vs-actions"

    table = find(".below-high-chart ~ .article-table-wrap", text: "31 déc. 2019")
    expect(table.evaluate_script("this.scrollWidth - this.clientWidth")).to eq(0)
  end

  it "show the whole table of what followed each signal of an indicator on a 320 px screen", :aggregate_failures do
    { "^NDX" => "NASDAQ 100", "^FCHI" => "CAC 40 Index" }.each do |symbol, name|
      seed_crosses(create(:index, symbol: symbol, name: name))
    end
    emulate_width(320)

    { "/articles/adx-indicator" => "+DI", "/fr/articles/indicateur-adx" => "+DI",
      "/articles/stochastic-oscillator" => "80", "/fr/articles/oscillateur-stochastique" => "80" }.each do |path, header|
      visit path

      expect(page).to have_css(".article-table-wrap[role=region] th", text: header)
      expect(hidden_widths).to eq([0]), path
    end
  end

  it "show the whole table of a leveraged fund on a 320 px screen", :aggregate_failures do
    dates = [Date.new(2021, 12, 31), Date.new(2022, 12, 30), Date.new(2023, 12, 29)]
    { "QQQ" => [100, 67.4, 145], "TQQQ" => [100, 20.9, 62.3] }.each do |symbol, closes|
      seed_asset_values(create(:etf, symbol: symbol), dates) { |_date, i| { close: closes[i] } }
    end
    emulate_width(320)

    %w[/articles/nasdaq-100-historical-returns /fr/articles/performance-nasdaq-100-historique].each do |path|
      visit path

      expect(page).to have_css(".article-table-wrap[role=region] th", text: /Three times|Triple/)
      expect(hidden_widths).to eq([0]), path
    end
  end

  it "show the whole table of the VIX by year on a 320 px screen", :aggregate_failures do
    dates = (Date.new(2025, 11, 3)..Date.new(2026, 1, 30)).select(&:on_weekday?)
    { "^VIX" => 20, "^GSPC" => 5_000 }.each do |symbol, close|
      seed_asset_values(create(:index, symbol: symbol), dates) { |_date, i| { close: close + (i.even? ? close / 20 : 0) } }
    end
    emulate_width(320)

    %w[/articles/vix-volatility-index /fr/articles/indice-vix-volatilite].each do |path|
      visit path

      expect(page).to have_css(".article-table-wrap[role=region] tbody tr", count: 2)
      expect(hidden_widths).to eq([0]), path
    end
  end

  it "show the whole table of yearly purchases on a 320 px screen", :aggregate_failures do
    dates = (Date.new(2023, 1, 1)..Date.new(2024, 1, 2)).to_a
    { "^SP500TR" => "S&P 500 with dividends reinvested", "^FCHI" => "CAC 40" }.each do |symbol, name|
      seed_asset_values(create(:index, symbol: symbol, name: name), dates) { |_date, i| { close: i.zero? ? 1 : 300 } }
    end
    emulate_width(320)

    %w[/articles/time-in-the-market-vs-timing-the-market /fr/articles/rater-les-meilleurs-jours-en-bourse].each do |path|
      visit path

      expect(page).to have_css(".article-table-wrap[role=region] tbody tr", count: 5)
      expect(hidden_widths).to eq([0]), path
    end
  end

  it "show the whole table of lump sums on a 320 px screen", :aggregate_failures do
    months = Array.new(40 * 12) { |i| Date.new(1986, 1, 1) >> i }
    { "^SP500TR" => "S&P 500 with dividends reinvested", "^FCHI" => "CAC 40" }.each do |symbol, name|
      seed_asset_values(create(:index, symbol: symbol, name: name), months) { |_date, i| { close: 100 + i } }
    end
    emulate_width(320)

    %w[/articles/lump-sum-vs-dollar-cost-averaging /fr/articles/investir-en-une-fois-ou-dca].each do |path|
      visit path

      expect(page).to have_css(".article-table-wrap[role=region] th", text: /1986–1989|2020–2024/, count: 2).and have_css("td", text: "100", minimum: 10)
      expect(hidden_widths.first).to eq(0), path
    end
  end

  it "show the whole tables of rebalanced mixes and of gold's share on a 320 px screen", :aggregate_failures do
    months = Array.new(62) { |i| (Date.new(2018, 12, 1) >> i).end_of_month }
    seed_asset_values(create(:etf, symbol: "SPY"), months) { |date, i| { close: date.year == 2019 ? 100 : 100 * (1.02**i) } }
    %w[AGG GLD].each { |symbol| seed_asset_values(create(:etf, symbol: symbol), months) { |_date, _i| { close: 100 } } }
    emulate_width(320)

    %w[/articles/portfolio-rebalancing /fr/articles/reequilibrer-son-portefeuille
       /articles/gold-vs-stocks /fr/articles/or-vs-actions].each do |path|
      visit path

      expect(page).to have_css("colgroup + thead + tbody td", count: 4)
      expect(page.evaluate_script(<<~JS)).to eq(0), path
        (wrap => wrap.scrollWidth - wrap.clientWidth)(document.querySelector("colgroup").closest(".article-table-wrap"))
      JS
    end
  end

  it "show the whole table of closes outside the Bollinger Bands on a 320 px screen", :aggregate_failures do
    sessions = (Date.new(1989, 11, 1)..).lazy.select(&:on_weekday?).first(1200)
    closes = Array.new(1200) { |i| 100 + (i % 2) }
    closes[60] = 96
    closes[200] = 105
    seed_asset_values(create(:index, symbol: "^GSPC", name: "S&P 500"), sessions) { |_date, i| { close: closes[i] } }
    emulate_width(320)

    %w[/articles/bollinger-bands /fr/articles/bandes-de-bollinger].each do |path|
      visit path

      expect(page).to have_css(".article-table-long-labels tbody th", count: 3)
      expect(page.evaluate_script(<<~JS)).to eq(0), path
        (wrap => wrap.scrollWidth - wrap.clientWidth)(document.querySelector(".article-table-long-labels").parentElement)
      JS
    end
  end

  it "show both tables that set two funds side by side whole on a 320 px screen", :aggregate_failures do
    %w[SPY EFA RSP].each_with_index do |symbol, fund|
      year_ends = (2001..2003).map { |year| Date.new(year, 12, 31) }
      seed_asset_values(create(:etf, symbol: symbol), year_ends) { |_date, i| { close: 100 + (40 * i) + (fund * i * i) } }
    end
    emulate_width(320)

    %w[/articles/msci-world-vs-sp-500 /fr/articles/msci-world-ou-sp-500
       /articles/stock-market-indexes-explained /fr/articles/indices-boursiers-expliques].each do |path|
      visit path

      expect(page).to have_css(".article-table-wrap[role=region] tbody th", count: 2)
      expect(hidden_widths).to eq([0]), path
    end
  end

  it "show the whole table of doubling times on a 320 px screen", :aggregate_failures do
    months = Array.new(26 * 12) { |i| Date.new(1988, 1, 1) >> i }
    index = create(:index, symbol: "^SP500TR", name: "S&P 500 with dividends reinvested")
    seed_asset_values(index, months) { |_date, i| { close: 100 * (1.005**i) } }
    emulate_width(320)

    %w[/articles/compound-interest-investing /fr/articles/interets-composes-investissement].each do |path|
      visit path

      expect(page).to have_css(".article-table-wrap[role=region] tbody th", count: 5)
      expect(hidden_widths).to eq([0]), path
    end
  end

  it "show the whole table of dividend funds in crashes on a 320 px screen", :aggregate_failures do
    months = Array.new(74) { |i| Date.new(2009, 11, 1) >> i }
    closes = months.map { |date| date.year > 2010 && date.month < 7 ? date.year : 50 }
    closes[0, 2] = [90, 100]
    { "^SP500TR" => :index, **%w[SCHD VYM VIG DVY JEPI].index_with(:etf) }.each do |symbol, type|
      seed_asset_values(create(type, symbol: symbol), months) { |_date, i| { close: closes[i] } }
    end
    emulate_width(320)

    %w[/articles/dividend-investing /fr/articles/investir-dans-les-dividendes].each do |path|
      visit path

      expect(page).to have_css(".article-table-compact tbody tr", count: 6)
        .and have_css("thead tr:last-child th", text: /\A20\d\d(–2010)?\z/, count: 6)
      expect(page.evaluate_script(<<~JS)).to eq(0), path
        (wrap => wrap.scrollWidth - wrap.clientWidth)(document.querySelector(".article-table-compact").parentElement)
      JS
    end
  end

  it "show the whole tables written in the guides on a 390 px screen", :aggregate_failures do
    emulate_width(390)

    %w[/articles/bitcoin-halving /fr/articles/halving-bitcoin
       /articles/golden-cross-death-cross /fr/articles/golden-cross-et-death-cross
       /articles/portfolio-rebalancing /fr/articles/reequilibrer-son-portefeuille
       /articles/index-funds-vs-etfs-vs-mutual-funds /fr/articles/etf-fonds-indiciels-fonds-actifs].each do |path|
      visit path

      expect(page).to have_css(".article-content > .article-table-wrap")
      expect(page.evaluate_script(<<~JS)).to all(eq(0)), path
        [...document.querySelectorAll(".article-content > .article-table-wrap")].map(wrap => wrap.scrollWidth - wrap.clientWidth)
      JS
    end
  end

  it "give each asset its row in a table of six returns", :aggregate_failures do
    ends = Date.new(2026, 12, 30)
    dates = [30, 20, 10, 5, 3, 1, 0].map { |years| ends.years_ago(years) }
    closes = [100, 400, 900, 1_500, 2_000, 2_600, 3_000]
    { "^GSPC" => "S&P 500", "^SP500TR" => "S&P 500 with dividends reinvested", "^DJI" => "Dow Jones Industrial Average",
      "^IXIC" => "NASDAQ Composite", "^NDX" => "NASDAQ 100", "^RUT" => "Russell 2000" }.each do |symbol, name|
      seed_asset_values(create(:index, symbol: symbol, name: name), dates) { |_date, i| { close: closes[i] } }
    end
    emulate_width(390)

    { "/articles/stock-market-indexes-explained" => "30 years", "/fr/articles/indices-boursiers-expliques" => "30 ans" }.each do |path, period|
      visit path

      within("table:has(td .visually-hidden)") do
        expect(page).to have_css("thead th", count: 5).and have_css("thead th:last-child", text: period)
        expect(page).to have_css("tbody th", count: 6).and have_css("tbody tr:last-child td:last-child", text: /\A\+12[.,]0\s?%\s\+2.900\s?%/)
        expect(all("td .visually-hidden", text: "total").map { |total| total.native.size.width }.uniq).to eq([1])
      end
      expect(page.evaluate_script(<<~JS)).to eq(0), path
        (wrap => wrap.scrollWidth - wrap.clientWidth)(document.querySelector("table:has(td .visually-hidden)").parentElement)
      JS
    end
  end

  it "show the whole tables of RSI readings on a 320 px screen", :aggregate_failures do
    sessions = (Date.new(2024, 10, 1)..).lazy.select(&:on_weekday?).first(110)
    closes = Array.new(30) { |i| 9_100 + (i % 2) } + ([7_000] * 10) + ([9_800] * 70)
    { "^GSPC" => "S&P 500", "^FCHI" => "CAC 40", "^NDX" => "NASDAQ 100" }.each do |symbol, name|
      seed_asset_values(create(:index, symbol: symbol, name: name), sessions) { |_date, i| { close: closes[i] } }
    end
    emulate_width(320)

    { "/articles/rsi-indicator" => 2, "/fr/articles/indicateur-rsi" => 3 }.each do |path, tables|
      visit path

      expect(page).to have_css(".article-table-wrap[role=region]", count: tables)
      expect(hidden_widths).to all(eq(0)), path
    end
  end

  it "show the whole table of yield levels on a 320 px screen", :aggregate_failures do
    dates = Array.new(13) { |month| Date.new(2001, 1, 2) >> month }
    { "^TNX" => 5, "^GSPC" => 100 }.each do |symbol, close|
      seed_asset_values(create(:index, symbol: symbol), dates) { |_date, i| { close: close + (i / 20.0) } }
    end
    emulate_width(320)

    %w[/articles/interest-rates-and-the-stock-market /fr/articles/taux-d-interet-et-bourse].each do |path|
      visit path

      expect(page).to have_css(".article-table-wrap[role=region] tbody tr", count: 7)
      expect(hidden_widths).to all(eq(0)), path
    end
  end

  it "show the whole tables of golden and death crosses on a 320 px screen", :aggregate_failures do
    sessions = (Date.new(2024, 1, 1)..).lazy.select(&:on_weekday?).first(400)
    { "^GSPC" => "S&P 500", "^FCHI" => "CAC 40", "^NDX" => "NASDAQ 100" }.each do |symbol, name|
      seed_asset_values(create(:index, symbol: symbol, name: name), sessions) do |_date, i|
        { close: i.between?(210, 299) ? 9_100 : 7_000 }
      end
    end
    emulate_width(320)

    { "/articles/golden-cross-death-cross" => 2, "/fr/articles/golden-cross-et-death-cross" => 3 }.each do |path, tables|
      visit path

      expect(page).to have_css(".article-table-wrap[role=region] tbody tr", minimum: tables)
      expect(hidden_widths).to be_present.and(all(eq(0))), path
    end
  end
end
