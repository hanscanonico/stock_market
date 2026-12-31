# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Famous patterns before and since they were published" do
  include ActiveSupport::Testing::TimeHelpers

  let(:pages) do
    %w[/returns-by-weekday /turn-of-the-month /sell-in-may /returns-by-month /golden-death-crosses /super-bowl-indicator
       /january-barometer]
  end

  # Small random moves, but Mondays lose 1% and Tuesdays gain it back until +weak_mondays_until+. No session on December 25.
  def seed_history(from: Date.new(1952, 1, 1), weak_mondays_until: 1973)
    random = Random.new(149)
    sessions = (from..Date.new(2026, 12, 1)).select { it.on_weekday? && !(it.month == 12 && it.day == 25) }
    close = 100.0
    seed_asset_values(create(:index, symbol: "^GSPC"), sessions) do |date, _i|
      weekly = date.year <= weak_mondays_until ? { 1 => -1.0, 2 => 1.0 }.fetch(date.wday, 0.0) : 0.0
      change = random.rand(-0.3..0.32) + weekly
      { close: close *= 1 + (change / 100) }
    end
  end

  def rows(table) = all("table")[table].all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }

  before do
    driven_by(:rack_test) unless RSpec.current_example.metadata[:js]
    travel_to(Date.new(2026, 12, 2))
  end

  it "splits each pattern at the year it was published and says what is left", :aggregate_failures do
    seed_history
    visit "/do-patterns-last"

    expect(page).to have_css("h1", text: "Do famous stock market patterns still work?")
    expect(page).to have_text(/Of these 9 patterns, \d+ (is|are) gone since (it was|they were) published/)
    expect(page).to have_text("What is left").and have_text("Each pattern is measured from January 1953")
    expect(all(".pattern-bars-name").map(&:text)).to eq(["Santa Claus rally", "January barometer", "Weak Mondays", "Strong Fridays",
                                                         "Super Bowl indicator", "Turn of the month", "Day before a holiday",
                                                         "Above the 200-day average", "November to April"])
    mondays = rows(0).find { it.start_with?("Weak Mondays") }
    expect(mondays).to match(/\AWeak Mondays \| −1\.2\d before 1974 \| \S+ since 1974 \| \S+ Gone \| Could be chance\z/)
    expect(all("table")[1].all("thead th").map(&:text)).to eq(["January barometer", "Super Bowl indicator"])
    expect(rows(1).map { it.split(" | ").first }).to eq(["Right before", "Right since", "Always saying “up”, since", "Extra before",
                                                         "Extra since", "What's left", "Beats chance"])
    expect(rows(1).first(3)).to match([/ \| \d+ of 20 \| \d+ of \d+\z/, / \| \d+ of 53 \|/, / \| \d+ of 53 \|/])
    expect(page).to have_text(/Since 1973, it was right \d+ years of 53: (fewer|more|as many)/)
    expect(page).to have_text("But with 9 patterns tested, about one time in 5 at least one of them passes by luck.")
    expect(page).to have_link("Frank Cross", href: "https://doi.org/10.2469/faj.v29.n6.67")
    expect(page).to have_text("The presidential cycle page has every term.")

    within(first("table")) { click_link "Turn of the month" }
    expect(page).to have_current_path("/turn-of-the-month")
  end

  it "speaks French" do
    seed_history
    visit "/fr/do-patterns-last"

    expect(page).to have_css("h1", text: "Les règles célèbres de la Bourse marchent-elles encore ?")
    expect(rows(0).find { it.start_with?("Le lundi faible") }).to match(/−1,2\d avant 1974 .* Disparu/)
  end

  it "leaves out the rules for the whole year without prices on both sides of their publication", :aggregate_failures do
    stub_const("FamousPatterns::ALL", FamousPatterns::ALL.map { |pattern| pattern.yearly ? pattern.with(year: 2026) : pattern })
    seed_history
    visit "/do-patterns-last"

    expect(page).to have_css("table", count: 1)
    expect(page).to have_no_text("Two rules that call the whole year")
  end

  context "on a phone", :js do
    after { clear_emulated_width }

    it "shows what is left of each pattern without scrolling the tables", :aggregate_failures do
      hidden = "[...document.querySelectorAll('.period-table-container')].map((table) => table.scrollWidth - table.clientWidth)"
      seed_history
      emulate_width(320)

      %w[/do-patterns-last /fr/do-patterns-last].each do |page_path|
        visit page_path
        expect(page.evaluate_script(hidden)).to eq([0, 0]), page_path
      end
    end
  end

  # Published in 2020 and measured from 2015, so that a short history holds both sides.
  it "is linked from the page of each pattern, and from the presidential cycle", :aggregate_failures do
    stub_const("FamousPatterns::ALL", FamousPatterns::ALL.map { it.with(year: 2020) })
    stub_const("Assets::FamousPatternsService::FIRST_YEAR", 2015)
    stub_const("Assets::FamousPatternsService::FIRST_CLOSE", Date.new(2014, 1, 1))
    seed_history(from: Date.new(2014, 1, 1), weak_mondays_until: 2020)
    pages.each do |path|
      visit path
      expect(page).to have_link("Do famous patterns still work?", href: "/do-patterns-last")
    end
    visit "/returns-by-weekday"
    expect(page).to have_text("Weak Mondays: gone since it was published in 2020.")

    visit "/presidential-cycle"
    click_link "Do famous patterns still work?"
    expect(page).to have_current_path("/do-patterns-last")
  end
end
