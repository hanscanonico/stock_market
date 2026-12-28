# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Worst fall of each year" do
  # Each year closes at these levels from its first working days, then stays there until its end or +last+.
  def seed(symbol, last: Date.new(2026, 3, 4), **years)
    closes = years.flat_map do |year, levels|
      days = (Date.new(year, 1, 2)..[Date.new(year, 12, 31), last].min).select(&:on_weekday?)
      days.map.with_index { |date, i| [date, levels.fetch(i, levels.last)] }
    end.to_h
    seed_asset_values(create(:index, symbol: symbol), closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
  end

  def rows(caption)
    within("[aria-label='#{caption}']") { all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") } }
  end

  def changes = all("[id^=study_now_]").map { |now| now.text.squish }
  def summaries = all("h2 ~ ul:has(+ figure)").map { |list| list.all("li").map { |item| item.text.squish } }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "gives this year's worst fall, how full years usually go, and each year", :aggregate_failures do
      seed("^GSPC", 2021 => [50, 10, 100], 2022 => [100, 90, 110], 2023 => [110, 88, 110], 2024 => [108.9, 120],
                    2025 => [120, 114, 132], 2026 => [130, 99, 105.6])
      visit "/bear-markets"
      click_link "Worst fall of each year", match: :first

      expect(page).to have_current_path("/intra-year-declines")
      expect(summaries).to eq([["In 2026, up to Mar 4, 2026, the worst fall is −25.0%, from Dec 31, 2025 to Jan 5.",
                                "The index fell 10% or more within 2 of 4 full years, and 1 of those years still ended higher.",
                                "The worst fall reached 7.5% or more in half of the full years. The average is 9.0%.",
                                "The calmest full year was 2024 (−1.0%) and the hardest 2023 (−20.0%)."]])
      expect(changes).to eq(["Since the end of 2025: −20.0%, at the close of Mar 4, 2026."])
      expect(page).to have_text("* Up to the close of Mar 4, 2026.")
      expect(rows("S&P 500: worst fall and change of each year")).to eq(
        ["2026* | −25.0% Dec 31, 2025 – Jan 5 | −20.0%", "2025 | −5.0% Dec 31, 2024 – Jan 3 | +10.0%", "2024 | −1.0% Dec 29, 2023 – Jan 2 | +9.1%",
         "2023 | −20.0% Dec 30, 2022 – Jan 3 | 0.0%", "2022 | −10.0% Dec 31, 2021 – Jan 4 | +10.0%"]
      )
      expect(all("tbody tr").map { |row| row.all("td").last[:class] }).to eq(["article-down", "article-up", "article-up", "", "article-up"])
    end

    it "never gives a fall of 0.0%", :aggregate_failures do
      seed("^GSPC", 2025 => [100], 2026 => [110, 109.99, 111])
      visit "/intra-year-declines"

      expect(summaries.first.first).to start_with("In 2026, up to Mar 4, 2026, the worst fall is −0.01%, from Jan 2 to Jan 5.")
      expect(rows("S&P 500: worst fall and change of each year").first).to eq("2026* | −0.01% Jan 2 – Jan 5 | +11.0%")
      expect(small_chart[:readings]).to eq(["2026* · year's change +11.0% · worst fall within the year −0.01%"])
    end

    it "opens from the list of statistics on the CAC 40 in French, for a year without any fall yet", :aggregate_failures do
      seed("^GSPC", 2025 => [100], 2026 => [90])
      seed("^FCHI", 2025 => [100], 2026 => [101, 105])
      visit "/fr/market-statistics"
      within("main") { click_link "Plus forte baisse de chaque année" }

      expect(all("h2").first(2).map(&:text)).to eq(["CAC 40", "S&P 500"])
      expect(summaries).to eq([["En 2026, au 4 mars 2026, l'indice n'a encore jamais clôturé plus bas qu'avant."],
                               ["En 2026, au 4 mars 2026, la plus forte baisse est de −10,0 %, du 31 décembre 2025 au 2 janvier."]])
      expect(changes).to eq(["Depuis fin 2025 : +5,0 %, à la clôture du 4 mars 2026.", "Depuis fin 2025 : −10,0 %, à la clôture du 4 mars 2026."])
      expect(rows("CAC 40\u00a0: plus forte baisse et variation de chaque année")).to eq(["2026* | 0,0 % | +5,0 %"])
      expect(rows("S&P 500\u00a0: plus forte baisse et variation de chaque année")).to eq(["2026* | −10,0 % 31 déc. 2025 – 2 janv. | −10,0 %"])
    end
  end

  context "with closes from before the S&P 500 held 500 stocks" do
    before { driven_by(:rack_test) }

    it "leaves them out" do
      closes = { 1955 => [40], 1956 => [40], 1957 => [40, 30, 44], 1958 => [44, 55], 1959 => [55] }
      seed("^GSPC", last: Date.new(1959, 1, 9), **closes)
      visit "/intra-year-declines"

      expect(all("tbody th").map(&:text)).to eq(%w[1959* 1958])
    end
  end

  context "before the first prices arrive" do
    before { driven_by(:rack_test) }

    it "explains itself" do
      visit "/intra-year-declines"

      expect(page).to have_css("h1", text: "How far stocks fall within each year").and have_no_css("table")
    end
  end

  it "draws the change of each year with its worst fall, and names every fifth year", :aggregate_failures, :js do
    years = (1999..2025).index_with { |_year| [100] }
    seed("^GSPC", **years, 2009 => [100, 60, 80], 2010 => [80, 72, 120], 2026 => [130, 99, 105.6])
    accept_cookie_consent
    visit "/intra-year-declines"

    expect(find(".small-chart-names").text.split).to eq(%w[2000 2005 2010 2015 2020 2025])
    find(".chart-reader-slider", visible: :all).send_keys(:right)
    expect(page).to have_css(".chart-reading", text: "2026* · year's change +5.6% · worst fall within the year −23.8%")
    find(".chart-reader-slider", visible: :all).send_keys(*([:left] * 16))
    expect(page).to have_css(".chart-reading", text: "2010 · year's change +50.0% · worst fall within the year −10.0%")
  end

  context "on a phone", :js do
    before { accept_cookie_consent }
    after { clear_emulated_width }

    it "shows whole tables", :aggregate_failures do
      seed("^FCHI", 2024 => [100], 2025 => [100, 48, 151], 2026 => [150, 80])
      emulate_width(320)
      visit "/fr/intra-year-declines"

      expect(page).to have_css(".period-table-container").and have_css(".column-chart")
      wide = "[...document.querySelectorAll('html, .period-table-container')].filter((e) => e.scrollWidth > e.clientWidth).length"
      expect(page.evaluate_script(wide)).to eq(0)
    end

    it "names fewer decades of a long history to a reader of larger text", :aggregate_failures do
      seed("^GSPC", **(1967..2026).index_with { |_year| [100, 120] })
      emulate_width(390)
      visit "/intra-year-declines"
      names = { "100%" => %w[1970 1980 1990 2000 2010 2020], "125%" => %w[1970 1990 2010], "200%" => %w[1970 2020] }

      names.each do |size, decades|
        page.execute_script("document.documentElement.style.fontSize = arguments[0]", size)
        expect(find(".small-chart-names").text.split).to eq(decades), size
      end
    end
  end
end
