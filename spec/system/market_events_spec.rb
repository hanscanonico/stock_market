# frozen_string_literal: true

require "rails_helper"

RSpec.describe "What happened next" do
  # A fall of 11% every 40 sessions, made up the next day.
  let(:closes) do
    (0...1_100).map { |session| (session % 40) == 39 ? 89.0 : 100.0 + ((session % 40) / 10.0) }
  end

  def seed(symbol, values = closes, factory: :stock)
    sessions = 0.step.lazy.map { |back| Date.current - back }.select(&:on_weekday?).first(values.size).reverse
    seed_asset_values(create(factory, symbol: symbol, name: "#{symbol} Corporation"), sessions) { |_date, i| { open: values[i], close: values[i] } }
  end

  def rows(caption)
    within("[aria-label='#{caption}']") { all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish } } }
  end

  it "opens the cases of a figure of the table, which fits a small phone", :aggregate_failures, :js do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    seed("NVDA")
    MarketEvents::MonthLaterService.call(asset: Asset.find_by_symbol("NVDA").tap { it.update!(last_synced_at: Time.current) })
    accept_cookie_consent
    emulate_width(320)
    visit "/fr/what-happened-next"

    expect(page).to have_css("#market_event_questions td", text: /\d+ % sur 26\ncontre \d+ %\z/)
    expect(page_overflow).to eq(0)
    within("#market_event_questions") { first("td a").click }
    expect(page).to have_current_path("/fr/what-happened-next/NVDA/falls-10-percent-in-a-week")
  ensure
    clear_emulated_width
  end

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "answers the question chosen in the form, next to any day", :aggregate_failures do
      seed("NVDA")
      visit "/market-statistics"
      within("main") { click_link "What happened next?" }
      select "falls 10% or more in a week", from: "Move"
      select "NVDA", from: "Asset"
      click_button "Show the past cases"

      expect(page).to have_current_path("/what-happened-next/NVDA/falls-10-percent-in-a-week")
      expect(page).to have_css("h1", text: "When Nvidia fell 10% or more in a week, what happened next?")
      expect(find_by_id("market_event_answer")).to have_text(/\AOn 27 separate occasions since \d{4}, Nvidia fell 10% or more in a week\. A month later it was higher in \d+% of cases, against \d+% after any day\.\z/)
      expect(find_by_id("market_event_chance")).to have_text(/\AWe drew 1,000 groups of 26 ordinary days at random\. \d+\.\d% of them had a median change a month later at least as (high|low) as after these cases\./)
      expect(rows("NVDA Corporation: what followed the cases, next to any day").map(&:first))
        .to eq(["Week 5 sessions", "Month 21 sessions", "3 months 63 sessions", "Year 252 sessions"])
      expect(rows("NVDA Corporation: every case and what followed").size).to eq(27)
      expect(page).to have_text("Ask 20 such questions and about one will look special by luck alone.")
      expect(page).to have_text("Most companies that disappeared aren't in our history")
    end

    it "fills in the alert of the next time" do
      seed("NVDA")
      visit "/what-happened-next/NVDA/falls-10-percent-in-a-week"
      click_link "Email me the next time it happens"

      expect(page).to have_current_path("/users/sign_up").and have_text(I18n.t("gates.alert_waiting"))
    end

    it "opens the alert form filled in for a member", :aggregate_failures do
      seed("NVDA")
      login_as(create(:user), scope: :user)
      visit "/what-happened-next/NVDA/falls-10-percent-in-a-week"
      click_link "Email me the next time it happens"

      expect(page).to have_current_path(new_indicator_alert_path, ignore_query: true)
      expect(page).to have_text("Filled in for you: ROC (5) crosses below -10")
    end

    it "fills in a price alert at the level a move in a day would reach", :aggregate_failures do
      seed("NVDA")
      login_as(create(:user), scope: :user)
      visit "/what-happened-next/NVDA/falls-5-percent-in-a-day"
      click_link "Email me if it falls to $96.81, 5% under the last close"

      expect(page).to have_field("Price to reach", with: "96.81")
    end

    it "lists a small sample without a share or a verdict, next to any day", :aggregate_failures do
      seed("NVDA", closes.first(400))
      visit "/what-happened-next/NVDA/falls-10-percent-in-a-week"

      expect(find_by_id("market_event_answer"))
        .to have_text(/\AOn 10 separate occasions since \d{4}, Nvidia fell 10% or more in a week\. That is too few to give a share or a verdict: here is each one\.\z/)
      expect(page).to have_css("#market_event_cases tbody tr", count: 10).and have_no_text("Is it chance?")
      expect(rows("NVDA Corporation: what followed the cases, next to any day").pluck(1)).to all(eq("— too few"))
      expect(rows("NVDA Corporation: what followed the cases, next to any day").map(&:last)).to all(match(/\A[+\-−]?\d+\.\d% \d+%\z/))
    end

    it "speaks French", :aggregate_failures do
      seed("NVDA")
      visit "/fr/what-happened-next/NVDA/falls-10-percent-in-a-week"

      expect(page).to have_css("h1", text: "Quand Nvidia a perdu 10 % ou plus en une semaine, que s'est-il passé ensuite ?")
      expect(find_by_id("market_event_answer")).to have_text(/\AÀ 27 reprises depuis \d{4}, Nvidia a perdu 10 % ou plus en une semaine\. Un mois plus tard, le cours était plus haut dans \d+ % des cas/)
      expect(page).to have_link("Me prévenir par e-mail la prochaine fois")
    end

    it "offers no alert for closes in a row" do
      seed("NVDA")
      visit "/what-happened-next/NVDA/5-lower-closes-in-a-row"

      expect(page).to have_text("No alert follows closes in a row yet.")
    end

    it "is linked from the pages of crosses, big moves and streaks, and from the RSI guide", :aggregate_failures do
      seed("^GSPC", factory: :index)
      { "/golden-death-crosses" => "What followed each death cross, for any stock or index",
        "/big-daily-moves" => "What followed a fall of 3% or more, for any stock or index",
        "/winning-and-losing-streaks" => "What followed 5 lower closes in a row, for any stock or index" }.each do |address, text|
        visit address
        click_link text
        expect(page).to have_css("h1", text: "When the S&P 500")
      end
      visit "/articles/rsi-indicator"
      click_link "What happened next?", href: "/what-happened-next/%5EGSPC/rsi-under-30"
      expect(page).to have_css("h1", text: "When the S&P 500 saw its RSI go under 30, what happened next?")
    end
  end

  context "on a 320 px screen", :js do
    before { accept_cookie_consent }

    after { clear_emulated_width }

    it "fits the page and the table of what followed in French; the list of cases scrolls beside its dates" do
      seed("BTC-USD", closes.map { |close| close * 1_000 }, factory: :crypto)
      emulate_width(320)
      visit "/fr/what-happened-next/BTC-USD/falls-10-percent-in-a-week"

      expect(page).to have_css("#market_event_summary thead th", text: "N'importe quel jour")
      wide = "[...document.querySelectorAll('html, .period-table-container:has(#market_event_summary)')].filter((e) => e.scrollWidth > e.clientWidth).length"
      expect(page.evaluate_script(wide)).to eq(0)
    end
  end
end
