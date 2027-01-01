# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stocks once the Fed turns" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test) unless RSpec.current_example.metadata[:js]
    travel_to(Time.utc(2022, 10, 21, 22))
  end

  def rows(id) = all("##{id} tr").map { |row| row.all("th, td").map { seen(it) }.join(" | ") }
  def seen(cell) = cell.all(".visually-hidden").map(&:text).reduce(cell.text) { |text, words| text.sub(words, "") }.squish
  def day(date) = date.strftime("%b %-d, %Y")

  it "opens from the list of statistics on the answer, the latest turn, each turn and the rule", :aggregate_failures do
    dates = seed_fed_market
    visit "/market-statistics"
    within("main") { click_link "Stocks once the Fed turns" }

    expect(find_by_id("fed_turn_answer")).to have_text(
      "The Fed started raising rates again on #{dates[650].strftime('%B %-d, %Y')}. A month after the only earlier " \
      "first rise since 2020, the S&P 500 was lower in 0 case out of 1, against 6% of the time after any day since " \
      "March 2020. This time, it was 1.8% lower. A year after the earlier first rise, it was higher in 1 case out of " \
      "1, against 100% of the time after any day."
    )
    expect(page).to have_text("The last turn was the first rise of #{dates[650].strftime('%B %-d, %Y')}, to 1.00–\u20601.25%.")
    expect(find_by_id("fed_turn_now")).to have_text("49")
    expect(find_by_id("fed_turn_now")).to have_text("−4.3%")
    expect(rows("fed_turns_raised_table")).to include("#{day(dates[650])} To 1.00–1.25% | −2% | — | — | — | —",
                                                      "Middle one and how many higher | +3% 1/1 | +9% 1/1 | +18% 1/1 | " \
                                                      "+36% 1/1 | —")
    expect(page).to have_css("#fed_turns_raised_table tfoot .visually-hidden", text: "1 of 1", count: 4)
    expect(page).to have_text("The middle one and the counts leave out the turn under way, of #{day(dates[650])}.")
    expect(rows("fed_turns_cut_table").first(2)).to eq(["Decision | 1 month | 3 months | 6 months | 1 year | 2 years",
                                                        "#{day(dates[50])} To 1.00–1.25% | +4% | +11% | +23% | +46% | +92%"])
    expect(page).to have_css("figure.named-lines-chart path.named-lines-other")
    expect(page).to have_text("The first here, the cut of #{dates[50].strftime('%B %-d, %Y')}, counts because the change " \
                              "before it, on #{dates[10].strftime('%B %-d, %Y')}, was a rise.")
    expect(page).to have_link("the list since 2003", href: FedMeetings::SOURCES.first)
    expect(page).to have_link("NBER", href: FedRateCycles::IndexPage::RECESSIONS)
  end

  it "links both ways with the Fed decision days and the guide to interest rates, in both languages", :aggregate_failures do
    seed_fed_market
    %w[/fed-decision-days /articles/interest-rates-and-the-stock-market].each do |path|
      visit path
      expect(page).to have_link(href: "/fed-rate-cycles")
    end
    %w[/fr/fed-decision-days /fr/articles/taux-d-interet-et-bourse].each do |path|
      visit path
      expect(page).to have_link(href: "/fr/fed-rate-cycles")
    end

    visit "/fed-rate-cycles"
    expect(page).to have_link("Fed decision days", href: "/fed-decision-days")
    expect(page).to have_link(href: "/articles/interest-rates-and-the-stock-market")
  end

  it "is in French too", :aggregate_failures do
    dates = seed_fed_market
    visit "/fr/fed-rate-cycles"

    expect(find_by_id("fed_turn_answer")).to have_text(
      "La Fed a recommencé à relever ses taux le #{I18n.l(dates[650], format: :long, locale: :fr)}. Un mois après la " \
      "seule première hausse précédente depuis 2020"
    )
    expect(find_by_id("fed_turn_answer")).to have_text("Cette fois, il était 1,8 % plus bas.")
    expect(page).to have_text("Chaque première baisse depuis 2020")
  end

  it "tells of a new cut before its first close and at it, and opens the chart on the cuts", :aggregate_failures do
    dates = seed_fed_market
    earlier = [[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.25], [dates[200], 1.5]]
    stub_fed_decisions([*earlier, [dates.last + 1, 1.25]])
    visit "/fed-rate-cycles"

    expect(find_by_id("fed_turn_answer")).to have_text("The Fed started cutting rates again on " \
                                                       "#{(dates.last + 1).strftime('%B %-d, %Y')}. The first close to " \
                                                       "count from isn't in yet. A month after the 2 earlier first cuts")
    expect(find_by_id("fed_turn_now")).to have_text("Its first close isn't in yet")
    expect(page).to have_text("The last turn was the first cut of #{(dates.last + 1).strftime('%B %-d, %Y')}")
    expect(find_by_id("fed_turns_cut", visible: :all)).to be_checked
    within(".fed-turns-chart[data-kind='cut']") do
      expect(page).to have_no_css("path.ages-chart-chosen, .small-chart-ends .is-chosen")
      expect(page).to have_css("svg[aria-label*='The line of the cut of #{day(dates.last + 1)} starts at its first close']")
      expect(page).to have_text("#{day(dates.last + 1)}: its line starts at its first close")
      expect(page).to have_no_text("stands out")
    end
    expect(page).to have_css(".fed-turns-chart[data-kind='raised'] path.ages-chart-chosen")

    stub_fed_decisions([*earlier, [dates.last, 1.25]])
    visit "/fr/fed-rate-cycles"
    expect(find_by_id("fed_turn_answer")).to have_text("L'horloge part de la clôture du " \
                                                       "#{I18n.l(dates.last, format: :long, locale: :fr)}, sans rien à " \
                                                       "mesurer encore.")
    expect(page).to have_text("Le milieu et les comptes laissent de côté le tournant en cours")
  end

  it "opens the chart on a new rise before its first close, with no line standing out", :aggregate_failures do
    dates = seed_fed_market
    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.25], [dates[200], 1.5],
                        [dates[250], 1.25], [dates.last + 1, 1.5]])
    visit "/fr/fed-rate-cycles"

    expect(find_by_id("fed_turns_raised", visible: :all)).to be_checked
    within(".fed-turns-chart[data-kind='raised']") do
      expect(page).to have_no_css("path.ages-chart-chosen, .small-chart-ends .is-chosen")
      expect(page).to have_css("svg[aria-label*='Celle de la hausse du " \
                               "#{I18n.l(dates.last + 1, format: '%-d %b %Y', locale: :fr)} part de sa première clôture']")
    end
  end

  it "shows each turn without a chart while no kind has two" do
    dates = seed_fed_market
    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[650], 1.5]])
    visit "/fed-rate-cycles"

    expect(page).to have_css("#fed_turns_raised_table")
    expect(page).to have_no_css("figure.named-lines-chart")
  end

  context "without prices" do
    it "says there are none" do
      visit "/fed-rate-cycles"

      expect(page).to have_text(I18n.t("movers.no_prices"))
    end
  end

  context "in a browser", :js do
    before do
      seed_fed_market
      accept_cookie_consent
    end

    after { clear_emulated_width }

    def cut_tables
      page.evaluate_script(<<~JS)
        [...document.querySelectorAll(".period-table-container")].filter(e => e.scrollWidth > e.clientWidth).map(e => e.ariaLabel)
      JS
    end

    it "switches the chart from the first rises to the first cuts, and reads a session", :aggregate_failures do
      visit "/fed-rate-cycles"
      expect(page).to have_css(".fed-turns-chart[data-kind='raised'] figure", visible: :visible)
      expect(page).to have_no_css(".fed-turns-chart[data-kind='cut'] figure", visible: :visible)

      find("label", text: "First cuts").click
      expect(page).to have_css(".fed-turns-chart[data-kind='cut'] figure", visible: :visible)
      expect(page).to have_no_css(".fed-turns-chart[data-kind='raised'] figure", visible: :visible)

      find(".fed-turns-chart[data-kind='cut'] .chart-reader-slider", visible: :all).send_keys(:home)
      expect(find(".fed-turns-chart[data-kind='cut'] figure")).to have_text("Session 0")
    end

    # The counts under the middle ones and any day that take more than one line.
    def wrapped_counts
      page.evaluate_async_script("document.fonts.ready.then(() => arguments[0]())")
      page.evaluate_script(<<~JS)
        [...document.querySelectorAll(".fed-turns tfoot td .period-table-note")].filter(e => e.getClientRects().length > 1 || e.offsetHeight > parseFloat(getComputedStyle(e).lineHeight) * 1.5).length
      JS
    end

    it "shows every column of both tables on a phone, each count on one line, in both languages", :aggregate_failures do
      [[390, "/fed-rate-cycles"], [320, "/fed-rate-cycles"], [390, "/fr/fed-rate-cycles"],
       [320, "/fr/fed-rate-cycles"]].each do |width, address|
        emulate_width(width)
        visit address
        expect(page).to have_css("#fed_turns_cut_table")
        expect([wrapped_counts, cut_tables, page_overflow]).to eq([0, [], 0])
      end
    end
  end
end
