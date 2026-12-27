# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Lists that answer before they explain" do
  include ActiveSupport::Testing::TimeHelpers

  def html = response.parsed_body

  def seed_until(last_session)
    dates = [Date.new(2024, 12, 31), Date.new(2025, 12, 31), Date.new(2026, 12, 31), last_session].uniq
    { stock: %w[NVDA AMD GLE.PA RI.PA], etf: %w[SPY XLK XLE], index: %w[^SP500TR] }.each do |type, symbols|
      symbols.each_with_index do |symbol, rank|
        asset = create(type, symbol: symbol, name: symbol, currency: symbol.end_with?(".PA") ? "EUR" : "USD")
        seed_asset_values(asset, dates) { |_date, i| { close: 10.0 + rank + i } }
      end
    end
  end

  def other_periods(path)
    get path
    html.at_css("h1 + p").text.squish.tr("\u00a0", " ")
  end

  context "with the closes of the new year's first months" do
    before do
      travel_to(Time.utc(2027, 2, 2, 9))
      seed_until(Date.new(2027, 2, 1))
    end

    %w[/best-performing-stocks /cac-40-stocks /largest-etfs /sp-500-sectors /stocks/semiconductors].each do |path|
      it "keeps the date and the method of #{path} under its table", :aggregate_failures do
        get path
        above, under = html.css("main p").partition { |line| (line <=> html.at_css("main table")).negative? }

        expect(above.size).to be_between(1, 2)
        expect(above.map(&:text).join(" ")).not_to match(/Prices follow the markets|not a forecast/)
        expect(under.map(&:text).join(" ")).to match(/Prices follow the markets.*the close of Feb 1, 2027\..*They are not a forecast\./mi)
      end
    end

    it "lists the finished years from the newest" do
      expect(%w[/best-performing-stocks /cac-40-stocks /largest-etfs].map { |path| other_periods(path) })
        .to all(eq("Other periods: 2026, 2025, month by month"))
    end
  end

  context "with the first session of the new year still to come" do
    before do
      travel_to(Time.utc(2027, 1, 1, 15))
      seed_until(Date.new(2026, 12, 31))
    end

    it "leaves the year that the page still shows out of the other periods", :aggregate_failures do
      expect(%w[/best-performing-stocks /cac-40-stocks /largest-etfs].map { |path| other_periods(path) })
        .to all(eq("Other periods: 2025, month by month"))
      expect(other_periods("/fr/cac-40-stocks")).to eq("Autres périodes : 2025, mois par mois")
    end
  end
end
