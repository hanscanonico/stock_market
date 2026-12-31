# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Dogs of the Dow" do
  include ActiveSupport::Testing::TimeHelpers

  # D leaves the Dow during 2026 and E takes its place. At the close of Dec 30, B and A have the highest yields of 2027;
  # at the close of Dec 31, C and A.
  let(:closes) do
    { "A" => [100, 80, 100, 100], "B" => [40, 50, 50, 80], "C" => [100, 100, 100, 40], "D" => [10, 10, 15, 15],
      "E" => [100, 100, 100, 100], "DIA" => [400, 400, 440, 440] }
  end

  before do
    stub_dogs_lists({ 2025 => { members: %w[A B C D], yields: { "B" => 5.0, "C" => 4.0 } },
                      2026 => { members: %w[A B C D], yields: { "A" => 4.1, "D" => 3.2 } },
                      2027 => { members: %w[A B C E], dividends: { "A" => 4, "B" => 3, "C" => 2, "E" => 0 } } }, size: 2)
    { "A" => "Alpha Inc.", "B" => "Bravo Corp", "C" => "Charlie Co.", "D" => "Delta Ltd", "E" => "Echo Inc." }.each do |symbol, name|
      create(:stock, symbol: symbol, name: name)
    end
  end

  def seed(through:, after: {})
    year_ends = %w[2024-12-31 2025-12-31 2026-12-30 2026-12-31]
    closes.each do |symbol, prices|
      bars = year_ends.zip(prices).to_h.select { |day, _| day <= through }
      seed_dog(symbol, bars.merge(after.fetch(symbol, {})), factory: symbol == "DIA" ? :etf : :stock)
    end
  end

  def rows(table) = all("table")[table].all("tbody tr, tfoot tr").map { |row| row.all("th, td").map { it.text.squish }.join(" | ") }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics and follows the year under way, on December 31", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 31, 18))
      seed(through: "2026-12-30")
      visit "/market-statistics"
      within("main") { click_link "Dogs of the Dow" }

      expect(page).to have_text("Every year so far. From 2025 to 2025, the ten did better than a Dow fund in 1 of 1 years, " \
                                "and made +12.5% a year against 0.0%.")
      expect(page).to have_text("From the last close of 2025 to Dec 30, 2026, they made +37.5% with dividends, against +10.0% for a Dow fund.")
      expect(all("main h2").map(&:text)).to eq(["The ten of 2026", "The ten for 2027, as they stand", "Every year, with dividends",
                                                "How it is counted", "See also"])
      expect(rows(0)).to eq(["Alpha Inc. A | 4.10% | +25.0%", "Delta Ltd D | 3.20% | +50.0%",
                             "The ten, on average |  | +37.5%", "Dow fund (DIA) |  | +10.0%"])
      expect(page).to have_text("The list is set at the last close of 2026. At the close of Dec 30, 2026, these ten have the " \
                                "highest yields: the last places can still change.")
      expect(page).to have_css("[role=region][aria-label='The ten for 2027, as they stand']")
      expect(rows(1)).to eq(["Bravo Corp B | 6.00%", "Alpha Inc. A | 4.00%"])
      expect(rows(2)).to match([/\A2026 to Dec 30 \| \+37\.5% \| \+10\.0% \| \d+%\z/, /\A2025 \| \+12\.5% \| 0\.0% \| \d+%\z/])
      expect(page).to have_text("The list of 2027 is worked out here: the regular dividend each member has declared for a " \
                                "year, divided by its last close of 2026. It hasn't been compared with a published list yet.")
      expect(page).to have_link("Alpha Inc.", href: "/instruments/A")
    end

    it "draws each full year of the ten, with what the fund made marked across it", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 5, 12))
      seed(through: "2026-12-31", after: closes.transform_values { |prices| { "2027-01-04" => prices.last } })
      visit "/dogs-of-the-dow"

      expect(small_chart[:legend]).to eq(["The ten", "Dow fund"])
      expect(small_chart[:readings].map { [*it].join }).to eq(["2025 · The ten +12.5% · Dow fund 0.0%", "2026 · The ten +37.5% · Dow fund +10.0%"])
      expect(small_chart[:names].compact_blank).to eq(["2026"])
    end

    it "sets the new ten once the last close of the year is stored, on the holiday", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 1, 12))
      seed(through: "2026-12-31")
      visit "/dogs-of-the-dow"

      expect(all("h2").first(2).map(&:text)).to eq(["The ten of 2027", "Every year, with dividends"])
      expect(page).to have_text("Set at the close of Dec 31, 2026. Their year starts with the first session of 2027.")
      expect(rows(0)).to eq(["Charlie Co. C | 5.00%", "Alpha Inc. A | 4.00%"])
      expect(rows(1).first).to match(/\A2026 \| \+37\.5% \| \+10\.0% \| \d+%\z/)
      expect(page).to have_text("From 2025 to 2026, the ten did better than a Dow fund in 2 of 2 years")
      expect(page).to have_no_text("as they stand").and have_no_text("to Dec 31, 2026")
    end

    it "follows the new ten from the first session of their year", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 5, 12))
      seed(through: "2026-12-31", after: { "A" => { "2027-01-04" => 110 }, "B" => { "2027-01-04" => 80 },
                                           "C" => { "2027-01-04" => 50 }, "E" => { "2027-01-04" => 100 },
                                           "DIA" => { "2027-01-04" => 462 } })
      visit "/dogs-of-the-dow"

      expect(page).to have_text("From the last close of 2026 to Jan 4, 2027, they made +17.5% with dividends, against +5.0% for a Dow fund.")
      expect(rows(0)).to eq(["Charlie Co. C | 5.00% | +25.0%", "Alpha Inc. A | 4.00% | +10.0%",
                             "The ten, on average |  | +17.5%", "Dow fund (DIA) |  | +5.0%"])
      expect(page).to have_text("Set at the close of Dec 31, 2026.")
    end

    it "says it in French", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 31, 18))
      seed(through: "2026-12-30")
      visit "/fr/dogs-of-the-dow"

      expect(page).to have_css("h1", text: "Les chiens du Dow : battent-ils le Dow ?", normalize_ws: true)
      expect(page).to have_text("Du dernier cours de clôture de 2025 au 30 décembre 2026, ils affichent +37,5 % dividendes compris, contre +10,0 % " \
                                "pour un fonds sur le Dow.", normalize_ws: true)
      expect(page).to have_text("La liste se fixe à la dernière clôture de 2026.")
      expect(rows(1)).to eq(["Bravo Corp B | 6,00 %", "Alpha Inc. A | 4,00 %"])
      expect(small_chart[:readings].join.tr("\u00A0\u202F", "  ")).to eq("2025 · Les dix +12,5 % · Fonds Dow 0,0 %")
    end

    it "leads from the pages of the ten, and of no other stock", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 1, 12))
      seed(through: "2026-12-31")

      visit "/instruments/C"
      within(".asset-guides") { click_link "Dogs of the Dow 2027" }
      expect(page).to have_current_path("/dogs-of-the-dow")
      visit "/instruments/B"
      expect(page).to have_css("h1").and have_no_link("Dogs of the Dow 2027")
    end

    it "gives the day the worked-out list was compared with the published one" do
      stub_dogs_lists({ 2026 => { members: %w[A B C D], yields: { "A" => 4.1, "D" => 3.2 } },
                        2027 => { members: %w[A B C E], dividends: { "A" => 4, "B" => 3, "C" => 2, "E" => 0 },
                                  checked_on: Date.new(2027, 1, 2) } }, size: 2)
      travel_to(Time.utc(2027, 1, 5, 12))
      seed(through: "2026-12-31")
      visit "/dogs-of-the-dow"

      expect(page).to have_text("It was compared with the list published by dogsofthedow.com on Jan 2, 2027: the ten are the same.")
    end

    it "keeps to the years it has once the next list is missing", :aggregate_failures do
      travel_to(Time.utc(2028, 1, 5, 12))
      seed(through: "2026-12-31", after: { "A" => { "2027-12-31" => 110 }, "B" => { "2027-12-31" => 80 },
                                           "C" => { "2027-12-31" => 50 }, "E" => { "2027-12-31" => 100 },
                                           "DIA" => { "2027-12-31" => 462 } })
      visit "/dogs-of-the-dow"

      expect(first("main h2").text).to eq("Every year, with dividends")
      expect(rows(0).first).to match(/\A2027 \| \+17\.5% \| \+5\.0% \|/)
      expect(page).to have_no_text("The ten of").and have_no_text("they made").and have_no_text("as they stand")
      visit "/instruments/C"
      expect(page).to have_css("h1").and have_no_link(text: "Dogs of the Dow")
    end

    it "explains itself before the first prices arrive" do
      visit "/dogs-of-the-dow"

      expect(page).to have_text("No closing prices yet.").and have_no_css("table")
    end
  end

  context "on a screen 320 px wide", :js do
    after { clear_emulated_width }

    it "shows the whole tables, in both languages" do
      travel_to(Time.utc(2026, 12, 31, 18))
      seed(through: "2026-12-30")
      emulate_width(320)

      ["/dogs-of-the-dow", "/fr/dogs-of-the-dow"].each do |path|
        visit path

        expect(page).to have_css(".period-table-container", count: 3)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0)), path
      end
    end
  end
end
