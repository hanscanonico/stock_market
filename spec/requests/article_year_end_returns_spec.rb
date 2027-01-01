# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Sentences of the guides about whole years" do
  include ActiveSupport::Testing::TimeHelpers

  let(:nasdaq) { create(:index, symbol: "^NDX", name: "NASDAQ 100") }
  let(:sp500) { create(:index, symbol: "^GSPC", name: "S&P 500") }
  let(:qqq) { create(:etf, symbol: "QQQ", name: "Invesco QQQ Trust") }

  def faq_answers
    schema = response.parsed_body.css('script[type="application/ld+json"]').map { JSON.parse(it.text) }
                     .find { it["@type"] == "FAQPage" }
    schema["mainEntity"].map { it.dig("acceptedAnswer", "text") }.join(" ")
  end

  def text = response.parsed_body.at_css("article").text.squish

  def modified_time = response.parsed_body.at_css('meta[property="article:modified_time"]')["content"]

  before do
    travel_to Time.zone.local(2027, 1, 2, 9)
    seed_december_closes(nasdaq, 1995..2025, rate: 10)
    seed_december_closes(sp500, 1995..2025, rate: 5)
    seed_december_closes(qqq, 2005..2025, rate: 12)
  end

  context "before the last close of 2026 is stored" do
    before { [nasdaq, sp500, qqq].each { seed_last_close(it, change: 2, on: Date.new(2026, 12, 30)) } }

    it "keeps the end of 2025 in every sentence of the Nasdaq 100 guide", :aggregate_failures do
      get "/articles/nasdaq-100-historical-returns"

      expect(text).to include(
        "To the end of 2025, the Nasdaq 100 returned about 10.0% a year over 10 years and 10.0% a year over 30, " \
        "against 5.0% and 5.0% for the S&P 500",
        "the QQQ fund returned about 12.0% a year over those 20 years"
      )
      expect(text).not_to include("end of 2026")
      expect(faq_answers).to include("To the end of 2025, without dividends, it was about 10.0% a year over 10 years")
      expect(modified_time).not_to eq("2026-12-31")
    end
  end

  context "once every last close of 2026 is stored" do
    before do
      seed_last_close(nasdaq, change: -50)
      seed_last_close(sp500, change: -70)
      seed_last_close(qqq, change: -50)
    end

    it "moves the Nasdaq 100 guide to the end of 2026, a loss included", :aggregate_failures do
      get "/articles/nasdaq-100-historical-returns"

      expect(text).to include(
        "To the end of 2026, the Nasdaq 100 returned about 1.7% a year over 10 years and 7.1% a year over 30, " \
        "against −7.4% and 0.7% for the S&P 500",
        "Counted in whole calendar years to the end of 2026, the Nasdaq 100 returned about 1.7% a year over 10 years"
      )
      expect(faq_answers).to include("To the end of 2026, without dividends, it was about 1.7% a year")
      expect(modified_time).to eq("2026-12-31")
    end

    it "writes the French guide with its own number formats" do
      get "/fr/articles/performance-nasdaq-100-historique"

      expect(text).to include("Jusqu'à fin 2026, le rendement du Nasdaq 100 a été d'environ 1,7 % par an sur 10 ans " \
                              "et 7,1 % par an sur 30 ans, contre −7,4 % et 0,7 % pour le S&P 500")
    end
  end

  context "with only the fund still waiting for its last close of 2026" do
    before do
      [nasdaq, sp500].each { seed_last_close(it, change: -50) }
      seed_last_close(qqq, change: 2, on: Date.new(2026, 12, 30))
    end

    it "keeps every sentence of the page at the end of 2025" do
      get "/articles/nasdaq-100-historical-returns"

      expect(text.scan(/to the end of (\d{4})/i).flatten.uniq).to eq(["2025"])
    end
  end

  describe "the S&P 500 guide" do
    let(:total_return) { create(:index, symbol: "^SP500TR", name: "S&P 500 (TR)") }

    before do
      seed_december_closes(total_return, 1995..2025, rate: 10)
      seed_last_close(total_return, change: -10)
      seed_last_close(sp500, change: 1)
    end

    it "gives the figures of the trailing table as it stood at the year's last close" do
      get "/articles/sp-500-historical-returns"

      trailing = response.parsed_body.css(".article-table").find { it.at_css("thead").text.include?("Period") }
      table = trailing.css("tbody tr").to_h do |row|
        [row.at_css("th").text.squish, row.at_css("td .article-figure").text.delete("+")]
      end
      expect(text).to include("to the end of 2026, with dividends reinvested, the S&P 500 returned about " \
                              "#{table['10 years']} a year over 10 years, #{table['15 years']} over 15, " \
                              "#{table['20 years']} over 20 and #{table['30 years']} over 30")
    end

    it "says what $100 became over 30 years, in both languages", :aggregate_failures do
      get "/articles/sp-500-historical-returns"
      expect(text).to include("Over those 30 years, $100 became about $1,430.")

      get "/fr/articles/performance-sp500-historique"
      expect(text).to include("Sur ces 30 ans, 100 dollars sont devenus environ 1 430 dollars.")
    end
  end

  describe "the CAC 40 guide" do
    let(:cac) { create(:index, symbol: "^FCHI", name: "CAC 40", currency: "EUR") }

    before do
      seed_december_closes(cac, 1995..2025, rate: 3)
      seed_last_close(cac, change: 1)
      seed_last_close(sp500, change: 1)
    end

    it "compares it with the S&P 500 at the end of the same year, in both languages", :aggregate_failures do
      get "/articles/cac-40-historical-returns"
      expect(text).to include("To the end of 2026, the CAC 40 returned about 2.8% a year over 10 years " \
                              "and 2.9% a year over 30, against 4.6% and 4.9% for the S&P 500, each in its own currency.")

      get "/fr/articles/performance-cac-40-historique"

      expect(text).to include("Jusqu'à fin 2026, le rendement du CAC 40 a été d'environ 2,8 % par an sur 10 ans " \
                              "et 2,9 % par an sur 30 ans, contre 4,6 % et 4,9 % pour le S&P 500, chacun dans sa devise.")
    end
  end
end
