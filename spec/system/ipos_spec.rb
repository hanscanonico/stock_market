# frozen_string_literal: true

require "rails_helper"

RSpec.describe "After an IPO" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test) unless RSpec.current_example.metadata[:js]
    travel_to(Time.utc(2026, 3, 2, 22))
  end

  def seed = seed_ipo_market(listed_as: "Old Times")

  def rows(table) = all("table")[table].all("tbody tr").map { |row| row.all("th, td").map { it.text.squish }.join(" | ") }

  it "opens from the list of statistics on the featured stock, beside the earlier ones", :aggregate_failures do
    seed
    visit "/market-statistics"
    within("main") { click_link "After an IPO" }

    expect(page).to have_text("SpaceX closed its first day, Jan 12, 2026, at $100.00. After 19 sessions, at the close of " \
                              "Feb 6, 2026, it stands at +19.0% from that close, dividends included; an S&P 500 fund (SPY) " \
                              "stands at +#{format('%.1f', ((126.0 / 107) - 1) * 100)}% over the same days. Of 2 earlier stocks " \
                              "(only companies still quoted when this site took them in), 1 had done better at that age, and the middle one stood at +85.5%.")
    expect(page).to have_text("Offer price: $135.00, what buyers in the offering paid.")
    expect(page).to have_css("figure.ages-chart path.ages-chart-outer")
    expect(page).to have_text("At session 21, 0 earlier stocks stood above the pale band and 0 below it")
    expect(rows(0)).to eq(["1 month 21 sessions | 2 | 50% | +94.5% | 50%"])
    expect(page).to have_text("These are companies still known today, so these figures flatter.")
    expect(page).to have_text("For the 4,112 with $100 million or more of yearly sales before their IPO, the closest to " \
                              "this list, 48.8% were worth their first close or less three years later, and the middle one " \
                              "had gained 2.6%")
    expect(rows(1).first(2)).to eq(["Anthropic PBC ANT Feb 2, 2026 | $83.00 | $50.00 | — | — | — | +32% SPY +3%",
                                    "Space Exploration Technologies Corp. SPCX Jan 12, 2026 | $135.00 | $100.00 | — | — | — | " \
                                    "+19% SPY +18%"])
    expect(rows(1).last).to start_with("Old Co OLD · listed as Old Times · back after a buyout Jan 5, 2026 | $10.00")
    expect(rows(1)[2]).to start_with("Mid Co MID Jan 6, 2026 | direct listing |")
    expect(page).to have_text("1 had been listed before and came back to the market after a buyout, a takeover or a bankruptcy")
  end

  it "sets another young stock beside the earlier ones, and sorts the list" do
    seed
    visit "/after-an-ipo"
    select "Anthropic, Feb 2026", from: "Set another new stock beside the earlier ones"
    click_button "Show"

    expect(page).to have_text("Anthropic closed its first day, Feb 2, 2026, at $50.00. After 4 sessions")
    expect(page).to have_text("1 had done better at that age, and the middle one stood at +4.0%.")

    click_link "Since"

    expect(rows(1).map { it.split.first(2).join(" ") }).to eq(["Old Co", "Anthropic PBC", "Space Exploration", "Mid Co"])
    expect(page).to have_css("th[aria-sort=descending] a[aria-current]", text: "Since")
    expect(page).to have_text("Anthropic closed its first day")

    click_link "First day"

    expect(rows(1).map { it.split.first(2).join(" ") }).to eq(["Anthropic PBC", "Space Exploration", "Mid Co", "Old Co"])
    expect(page).to have_css("th[aria-sort=descending] a[aria-current]", text: "First day")
  end

  it "is in French too" do
    seed
    visit "/fr/after-an-ipo"

    expect(page).to have_text("SpaceX a clôturé son premier jour, le 12 janvier 2026, à 100,00 $. Après 19 séances, " \
                              "à la clôture du 6 février 2026, elle en est à +19,0 % depuis cette clôture")
    expect(page).to have_text("Sur 2 actions précédentes (seulement des sociétés encore cotées quand ce site les a ajoutées), " \
                              "1 avait fait mieux à cet âge, et celle du milieu en était à +85,5 %.")
  end

  it "is reached from the page of a stock in the list" do
    seed
    visit "/instruments/ANT"
    click_link "Anthropic since its first day on the market, beside other new stocks"

    expect(page).to have_text("Anthropic closed its first day")
  end

  context "without prices" do
    it "says there are none" do
      visit "/after-an-ipo"

      expect(page).to have_text(I18n.t("movers.no_prices"))
    end
  end

  it "names a stock asked for that it can't set beside the others yet, and shows the featured one", :aggregate_failures do
    seed_ipo_market(also: { "NEWC" => { first_day: "2026-03-02", offer: "20" } })
    create(:stock, symbol: "NEWC", name: "Newco Inc.")
    visit "/after-an-ipo?stock=NEWC"

    expect(page).to have_text("Newco Inc. (NEWC) can't be set beside the others yet: its prices since its first day " \
                              "on the market aren't stored yet. Here is SpaceX instead.")
    expect(page).to have_text("SpaceX closed its first day")
    expect(page).to have_select(selected: "SpaceX, Jan 2026", with_options: ["Mid Co (MID), Jan 2026"])
  end

  context "in a browser", :js do
    before do
      seed
      accept_cookie_consent
    end

    after { clear_emulated_width }

    def list_overflow = page.evaluate_script("(l => l.scrollWidth - l.clientWidth)(document.getElementById('list'))")

    def broken_notes
      page.evaluate_script(<<~JS)
        [...document.querySelectorAll("#list :is(.ipo-list-day, .ipo-list-date, .ipo-list-index)")]
          .filter(e => e.offsetParent && e.getBoundingClientRect().height > 1.5 * parseFloat(getComputedStyle(e).lineHeight))
          .map(e => e.textContent.trim())
      JS
    end

    def columns = all("#list thead th", visible: :visible).size

    it "puts each first day under the stock's name, keeps dates and the index on one line on a desktop, and every column", :aggregate_failures do
      emulate_width(1280)
      visit "/after-an-ipo"
      expect(page).to have_css("#list tbody th .ipo-list-day", text: "Jan 12, 2026", count: 1)
      expect(page).to have_no_css("#list td", text: "Jan 12, 2026")
      expect([columns, broken_notes, list_overflow]).to eq([7, [], 0])

      emulate_width(390)
      visit "/after-an-ipo"
      expect([columns, list_overflow, page_overflow]).to eq([5, 0, 0])

      emulate_width(320)
      visit "/fr/after-an-ipo"
      expect(page).to have_css("#list tbody th .ipo-list-day", text: "12 janv. 2026", visible: :visible)
      expect(broken_notes).to all(start_with("SPY"))
      expect([columns, list_overflow, page_overflow]).to eq([5, 0, 0])
    end
  end
end
