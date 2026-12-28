# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Overnight and session returns" do
  include UnderTheNavbar

  # Each year has one night and one session that move, in percent, among days that don't.
  def seed(symbol, factory = :etf, **years)
    close = 100.0
    bars = years.flat_map do |year, (night, session)|
      (Date.new(year, 1, 2)..Date.new(year, 12, 28)).select { |date| date.on_weekday? && date <= Date.new(2026, 3, 4) }.map.with_index do |date, i|
        open = i == 1 ? close * (1 + (night / 100.0)) : close
        close = i == 1 ? open * (1 + (session / 100.0)) : open
        [date, [open, close]]
      end
    end.to_h
    seed_asset_values(create(factory, symbol: symbol), bars.keys) do |date, _i|
      { open: bars[date].first, close: bars[date].last }
    end
  end

  def rows(caption)
    within("[aria-label='#{caption}']") { all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") } }
  end

  def summaries = all("h2 + ul:not(.see-also-links)").map { |list| list.all("li").map { |item| item.text.squish } }
  def legend = first(".growth-chart .small-chart-legend").all("[data-chart-reading-target]").map(&:text)

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "gives what each part gained this year, since the start and in each full year", :aggregate_failures do
      seed("SPY", 2023 => [50, 0], 2024 => [10, -20], 2025 => [2, 5], 2026 => [-3, 1])
      visit "/market-statistics"
      within("main") { click_link "Overnight and session returns" }

      expect(page).to have_current_path("/overnight-returns")
      expect(summaries).to eq([["In 2026, up to Mar 4, 2026: −3.0% overnight and +1.0% during the session.",
                                "Since Jan 2, 2023, $100 invested only overnight has become $163, and $100 invested only during the session $85. " \
                                "Invested all the time: $139.",
                                "The night did better than the session in 1 of 2 full years.",
                                "0% of nights and 0% of sessions ended higher."]])
      expect(rows("S&P 500 (SPY): overnight and session returns by year")).to eq(
        ["2026 | −3.0% | +1.0% | −2.0%", "2025 | +2.0% | +5.0% | +7.1%", "2024 | +10.0% | −20.0% | −12.0%"]
      )
      expect(all("tbody tr").last.all("td").pluck(:class)).to eq(%w[article-up article-down article-down])
    end

    it "says what day trading would have brought, before and after costs", :aggregate_failures do
      seed("SPY", 2025 => [2, 5], 2026 => [-3, -20])
      visit "/overnight-returns"

      # 303 days of two orders at 0.01% leave 94.1% of the 84.
      expect(page).to have_css("h2 + p", text: "Buying the S&P 500 (SPY) at every open and selling it at every close since Jan 2, 2025 would have turned $100 into $84 before costs, " \
                                               "and into $79 with costs of 0.01% an order.")
      expect(page).to have_link("a study", href: "https://ideas.repec.org/p/fgv/eesptd/525.html")
    end

    it "opens on the CAC 40 in French, from the last close of 2001 and in euros", :aggregate_failures do
      seed("^FCHI", :index, 2001 => [10, 10], 2002 => [10, -20], 2003 => [6, 1])
      seed("QQQ", 2025 => [2, 5], 2026 => [-3, 1])
      visit "/fr/overnight-returns"

      expect(all("h2")[1..2].map(&:text)).to eq(["CAC 40", "Nasdaq 100 (QQQ)"])
      expect(summaries.first.second).to eq("Depuis le 28 décembre 2001, 100 € investis seulement la nuit sont devenus 117 €, et 100 € investis seulement en séance 81 €. " \
                                           "Investis en permanence : 94 €.")
      expect(page).to have_css("h2 + p", text: "Acheter le CAC 40 à chaque ouverture et le revendre à chaque clôture depuis le 28 décembre 2001 aurait transformé 100 € en 81 €")
      expect(summaries.first.third).to eq("La nuit a fait mieux que la séance dans 1 des 1 années complètes.")
      expect(rows("CAC 40\u00a0: gains de nuit et en séance par année")).to eq(["2003 | +6,0 % | +1,0 % | +7,1 %", "2002 | +10,0 % | −20,0 % | −12,0 %"])
      expect(summaries.last.drop(2)).to eq(["0 % des nuits et 1 % des séances ont fini en hausse."])
    end
  end

  context "before the first prices arrive" do
    before { driven_by(:rack_test) }

    it "explains itself" do
      visit "/overnight-returns"

      expect(page).to have_css("h1", text: "What the stock market gains overnight").and have_no_css("table")
    end
  end

  it "draws what a sum became, and says it month by month in the legend", :aggregate_failures, :js do
    seed("SPY", 2024 => [10, -20], 2025 => [50, 0])
    accept_cookie_consent
    visit "/overnight-returns"
    slider = first(".growth-chart .chart-reader-slider", visible: :all)

    expect(legend).to eq(["Dec 2025", "Overnight $165", "During the session $80", "All the time $132"])
    slider.send_keys(:home)
    expect(legend).to eq(["Jan 2, 2024", "Overnight $100", "During the session $100", "All the time $100"])
    slider.send_keys(:right)
    expect(slider["aria-valuetext"]).to eq("Jan 2024 · Overnight $110 · During the session $80 · All the time $88")
    first(".growth-chart svg").hover
    expect(legend.first).to eq("Dec 2024")
    find("h1").hover
    expect(legend.first).to eq("Dec 2025")
  end

  context "on a 320 px screen", :js do
    before { accept_cookie_consent }
    after { clear_emulated_width }

    it "leads from the title of a chart to what its scale means, under the bar at the top" do
      seed("SPY", 2024 => [10, -20], 2025 => [50, 0])
      emulate_width(320)
      visit "/overnight-returns"
      click_link "log scale"

      expect(space_under_the_bar("document.getElementById('log_scale')")).to be_between(0, 20)
    end

    it "shows whole tables", :aggregate_failures do
      seed("SPY", 2024 => [45, -55], 2025 => [93, 28], 2026 => [44, -55])
      emulate_width(320)
      visit "/fr/overnight-returns"

      expect(page).to have_css(".period-table-container").and have_css(".growth-chart")
      wide = "[...document.querySelectorAll('html, .period-table-container')].filter((e) => e.scrollWidth > e.clientWidth).length"
      expect(page.evaluate_script(wide)).to eq(0)
    end
  end
end
