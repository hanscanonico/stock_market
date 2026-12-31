# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketStatistics::Pictures do
  def seed(type, symbol, changes, from: Date.new(2019, 12, 2))
    seed_steady_closes(create(type, symbol: symbol, currency: "USD"), from..Date.new(2022, 1, 7), changes)
  end

  def texts
    MarketStatistics::GROUPS.keys.map do |group|
      described_class.of(group).then { [it.title, it.caption, it.path] }.map { |text| text.tr("\u00A0\u202F", " ") }
    end
  end

  context "with prices" do
    before do
      changes = { "2020-04-01" => 1.1, "2020-09-01" => 0.7, "2021-01-04" => 1.5 }
      seed(:index, "^GSPC", changes)
      seed(:index, "^SP500TR", changes, from: Date.new(2015, 12, 1))
      { "XLY" => 0.9, "XLK" => 1.1, "XLE" => 1.2 }.each { |symbol, change| seed(:etf, symbol, { "2022-01-04" => change }) }
    end

    it "names the page behind each picture, and the extreme that it shows" do
      expect(texts).to eq([
        ["S&P 500 sectors in 2022", "Best: Energy, +20.0%", "/sp-500-sectors"],
        ["S&P 500: return per year, by years held", "Over 5 years: −5.1% to +2.9%", "/holding-periods"],
        ["S&P 500: average change of each month", "Best: January, +25.0%", "/returns-by-month"],
        ["S&P 500: average change by year of a US president's term", "Best: the first year, +50.0%", "/presidential-cycle"],
        ["S&P 500: how far below its last high", "Deepest: −30.0%, in 2020", "/bear-markets"],
        ["S&P 500: record closes in each year", "Most: 1, in 2021", "/record-highs"]
      ])
    end

    it "draws each column alone, and wide where there are few", :aggregate_failures do
      charts = %i[rankings returns calendar events].map { |group| described_class.of(group).chart }

      expect(charts.map(&:marks)).to all(be_empty)
      expect(charts.map { |chart| chart.above[/h([\d.]+)/, 1] }).to eq(%w[7.0 17.5 5.83 17.5])
    end

    it "shows the CAC 40 to a French reader, once it has prices", :aggregate_failures do
      seed(:index, "^FCHI", { "2020-03-02" => 0.6, "2020-05-04" => 1.2 })

      I18n.with_locale(:fr) do
        expect(texts.first).to eq(["Les secteurs du S&P 500 en 2022", "En tête : Énergie, +20,0 %", "/fr/sp-500-sectors"])
        expect(texts.values_at(2, 4)).to eq([
          ["CAC 40 : variation moyenne de chaque mois", "Le meilleur : mai, +10,0 %", "/fr/returns-by-month"],
          ["CAC 40 : baisse depuis le dernier sommet", "Au plus bas : −40,0 %, en 2020", "/fr/bear-markets"]
        ])
      end
    end
  end

  context "with prices for both indexes" do
    before do
      changes = { "2020-03-02" => 0.7, "2021-01-04" => 1.5 }
      ["^GSPC", "^FCHI"].each { |symbol| seed(:index, symbol, changes) }
      seed(:index, "^SP500TR", changes, from: Date.new(2015, 12, 1))
    end

    it "works out the figures of no other index than the one it shows", :aggregate_failures do
      studies = { returns: [Assets::HoldingPeriodsService, "^SP500TR"], calendar: [Assets::CalendarMonthsService, "^GSPC"],
                  falls: [Assets::BearMarketsService, "^GSPC"], records: [Assets::RecordHighsService, "^GSPC"] }

      studies.each do |group, (study, symbol)|
        allow(study).to receive(:call).and_call_original
        expect(described_class.of(group).title).to start_with("S&P 500")
        expect(study).to have_received(:call).with(hash_including(symbol: symbol))
        expect(study).to have_received(:call).once
      end
    end
  end

  context "with sectors that passed others since the last closes" do
    it "ranks them at the current prices, in the order of their page if level, without the one that has no return yet", :aggregate_failures do
      returns = { "XLY" => -1.0, "XLC" => nil, "XLE" => 6.0, "XLK" => 4.0, "XLF" => 6.0, "XLB" => 4.0, "XLI" => 6.0, "XLP" => 4.0, "XLU" => 6.0, "XLV" => 4.0, "XLRE" => 6.0 }
      rows = returns.map { |symbol, change| instance_double(Assets::GroupReturnsService::Row, symbol: symbol, returns: { year_to_date: change }) }
      allow(Sectors::IndexPage).to receive(:build).and_return(instance_double(Sectors::IndexPage, rows: rows, period: :year_to_date, year: 2026))

      picture = described_class.of(:rankings)
      expect(picture.caption).to eq("Best: Energy, +6.0%")
      expect(picture.chart.values.keys).to eq(%w[XLE XLF XLI XLU XLRE XLK XLB XLP XLV XLY])
      expect(picture.chart.values.values_at("XLE", "XLK", "XLY")).to eq([[6.0], [4.0], [-1.0]])
    end
  end

  context "with a hundred years of falls" do
    it "draws some of them, the deepest included", :aggregate_failures do
      months = Array.new(1200) { |month| [Date.new(1927, 1, 1) >> month, month == 77 ? -61.8 : -(month % 9)] }
      index = BearMarkets::IndexPage::Index.new(name: "S&P 500", symbol: "^GSPC", result: instance_double(Articles::DrawdownsService::Result, lowest_months: months))
      allow(BearMarkets::IndexPage).to receive(:build).and_return(instance_double(BearMarkets::IndexPage, first_index: index))

      picture = described_class.of(:falls)
      expect(picture.caption).to eq("Deepest: \u221261.8%, in 1933")
      expect(picture.chart.points.size).to be_between(150, 250)
      expect(picture.chart.deepest.fall).to eq(-61.8)
    end
  end

  context "with a page that fails" do
    it "does without its picture, and reports the error", :aggregate_failures do
      error = ZeroDivisionError.new
      allow(RecordHighs::IndexPage).to receive(:build).and_raise(error)
      allow(Sentry).to receive(:capture_exception)

      expect(described_class.of(:records)).to be_nil
      expect(Sentry).to have_received(:capture_exception).with(error)
    end
  end

  context "without prices" do
    it "has no picture, but that of the closes of the CAC 40 that the app holds" do
      expect(MarketStatistics::GROUPS.keys.select { |group| described_class.of(group) }).to eq([:returns])
    end
  end
end
