# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The look of a price chart", :js do
  include ActiveSupport::Testing::TimeHelpers

  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple", currency: "USD") }

  before do
    travel_to(Time.utc(2026, 12, 23, 20, 15))
    days = (Date.new(2021, 12, 1)..Date.new(2026, 12, 22)).select(&:on_weekday?)
    seed_asset_values(apple, days) { |_date, i| { close: 0.5 + (i * 0.1) } }
  end

  def open_chart(path, **)
    visit "#{path}?#{{ ** }.to_query}"
    price_chart_id
  end

  def marks = read_price_chart("chart.scales.x.ticks.map((mark) => mark.label.join(' '))")
  def legend = read_price_chart("chart.legend.options.display ? chart.legend.legendItems.map((item) => item.text) : []")

  it "marks the days, weeks, months or years of the period, a new year by its number", :aggregate_failures do
    { "1w" => ["Dec 16 2026", "Dec 17", "Dec 18", "Dec 21", "Dec 22"], "1m" => ["Nov 23 2026", "Nov 30", "Dec 7", "Dec 14", "Dec 21"],
      "1y" => %w[2026 Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec], "all" => %w[2022 Jul 2023 Jul 2024 Jul 2025 Jul 2026 Jul] }.each do |range, names|
      open_chart("/instruments/AAPL", range: range)
      expect(marks).to eq(names)
    end
    expect(name_under_the_pointer("2026-12-01")).to eq("Tue, Dec 1, 2026")
  end

  it "names a new year under its first mark, even after its first session", :aggregate_failures do
    open_chart("/instruments/AAPL", start_date: "2025-12-20", end_date: "2026-01-20")
    expect(marks).to eq(["Dec 22", "Dec 29", "Jan 5 2026", "Jan 12", "Jan 19"])

    open_chart("/instruments/AAPL", start_date: "2025-10-20", end_date: "2026-02-13")
    expect(marks).to eq(["Oct 20", "Nov 3", "Nov 17", "Dec 1", "Dec 15", "Dec 29", "Jan 12 2026", "Jan 26", "Feb 9"])
  end

  it "writes its dates in French on a French page", :aggregate_failures do
    open_chart("/fr/instruments/AAPL", range: "6m")

    expect(marks).to eq(["juil. 2026", "août", "sept.", "oct.", "nov.", "déc."])
    expect(name_under_the_pointer("2026-12-01")).to eq("mar. 1er déc. 2026")
  end

  context "with a long time without prices" do
    let(:quarters) { [Date.new(2008, 12, 31), Date.new(2009, 3, 31), Date.new(2009, 6, 30), Date.new(2009, 8, 31)] }

    before do
      days = (Date.new(2008, 1, 2)..Date.new(2008, 9, 30)).select(&:on_weekday?) +
             quarters + (Date.new(2009, 9, 1)..Date.new(2010, 6, 30)).select(&:on_weekday?)
      seed_asset_values(create(:commodity, symbol: "PA=F"), days) { |_date, i| { close: 200.0 + i } }
    end

    it "keeps its marks apart, and those of the years before others" do
      open_chart("/instruments/PA=F", start_date: "2008-01-01", end_date: "2010-06-30")

      expect(marks).to eq(%w[2008 Apr Jul 2009 Oct 2010 Apr])
    end
  end

  describe "on a phone" do
    before { emulate_width(400) }
    after { clear_emulated_width }

    it "has fewer marks, none over another" do
      open_chart("/instruments/AAPL", range: "1y")

      expect(marks).to eq(%w[2026 Mar May Jul Sep Nov])
    end
  end

  it "names its lines as soon as there are two", :aggregate_failures do
    open_chart("/instruments/AAPL")
    expect(legend).to be_empty

    open_chart("/instruments/AAPL", sma_periods: [20])
    eventually(eq(["Apple", "SMA 20"])) { legend }
  end

  it "fits its vertical axis to the prices, and never goes under zero", :aggregate_failures do
    open_chart("/instruments/AAPL", range: "1y")
    lowest, highest = read_price_chart("[Math.min, Math.max].map((most) => most(...chart.data.datasets[0].data))")
    expect(read_price_chart("[chart.scales.y.min, chart.scales.y.max]")).to match([be_between(lowest - 2, lowest), be_between(highest, highest + 2)])

    open_chart("/instruments/AAPL", range: "all")
    expect(read_price_chart("chart.scales.y.min")).to eq(0)
  end

  it "draws the bars of the first and last days whole", :aggregate_failures do
    open_chart("/instruments/AAPL", range: "1m")
    click_button "Bar"

    expect(price_chart_types).to eq(["bar"])
    eventually(eq([true, true])) do
      read_price_chart(<<~JS)
        [0, -1].map((day) => chart.getDatasetMeta(0).data.at(day))
          .map(({ x, width }) => x - width / 2 >= chart.chartArea.left && x + width / 2 <= chart.chartArea.right)
      JS
    end
  end
end
