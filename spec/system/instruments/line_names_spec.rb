# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The names of a chart's lines", :js do
  let(:days) { (Date.new(2026, 1, 5)..Date.new(2026, 6, 30)).select(&:on_weekday?) }
  let(:growing) { { "AAPL" => 1.0, "MSFT" => -0.5 } }

  before do
    growing.each do |symbol, step|
      seed_asset_values(create(:stock, symbol: symbol, name: "#{symbol} Inc."), days) { |_date, i| { close: 100.0 + (step * i) } }
    end
  end

  def open_comparison
    visit "/instruments/AAPL?range=all&compare_with=MSFT"
    price_chart_id
  end

  # Of each line: its name, on one row to three, the figure under it, and the height between the first and the last.
  def names
    beside_the_plot.slice_after { |text, *| text.match?(/\A[+-]?[$€]?[\d,.]+[%M]?\z/) }.map do |*rows, figure|
      [rows.map(&:first).join("\n"), figure.first, (rows.first.last + figure.last) / 2]
    end
  end

  # The lines tied to their names by a stroke, with how far from the edge of the plot each stroke starts, in pixels.
  def tied
    read_price_chart(<<~JS)
      {
        const { ctx, chartArea: { right }, data: { datasets } } = chart
        const colors = datasets.map(({ borderColor }) => { ctx.strokeStyle = borderColor; return ctx.strokeStyle })
        const found = {}
        let start
        ctx.moveTo = (x) => { start = x }
        ctx.lineTo = (x) => {
          if (x > right + 2) found[datasets[colors.indexOf(ctx.strokeStyle)]?.name] = Math.round(right - start)
        }
        chart.draw()
        delete ctx.moveTo
        delete ctx.lineTo
        chart.draw()
        return found
      }
    JS
  end

  def marks = read_price_chart("chart.scales.y.ticks.map(({ label }) => label)")

  def plot_and_canvas = read_price_chart("[chart.chartArea.right, chart.width]")

  def beside_the_plot
    plot, = plot_and_canvas
    written_on_the_chart.select { |_text, x, _y| x > plot }
  end

  # How far the widest text beside the plot goes past the edge of the canvas, in pixels.
  def past_the_edge
    ends = beside_the_plot.map { |text, x, _y| x + read_price_chart("chart.ctx.measureText('#{text}').width") }
    ends.max - plot_and_canvas.last
  end

  def legend_shown? = read_price_chart("chart.legend.options.display")

  it "stand at their ends with the change of each, instead of a legend", :aggregate_failures do
    open_comparison
    above, below = names

    expect([above, below].map { it.first(2) }).to eq([["AAPL", "+126.0%"], ["MSFT", "-63.00%"]])
    expect(above.last).to be < below.last
    expect(tied).to be_empty
    expect(legend_shown?).to be(false)
    expect(under_the_pointer("2026-06-30").drop(1)).to eq(["AAPL Inc.: +126%", "MSFT Inc.: -63%"])
  end

  it "give the change of the last day in view, on a chart that keeps its width", :aggregate_failures do
    open_comparison
    plot, = plot_and_canvas
    read_price_chart("chart.zoomScale('x', { min: 0, max: 50 })")

    expect(names.map { it.first(2) }).to eq([["AAPL", "+50.00%"], ["MSFT", "-25.00%"]])
    expect(plot_and_canvas.first).to eq(plot)
  end

  context "with figures wider in the middle than at the ends" do
    # Up to +111.1%, whose digits are narrow.
    let(:growing) { { "AAPL" => 111.1 / (days.size - 1), "MSFT" => 0.01 } }

    before do
      %w[^TNX ^IRX].each do |symbol|
        rate = create(:interest_rate, symbol: symbol, name: symbol)
        seed_asset_values(rate, days) { { close: 9.99 } }
        rate.asset_values.chronological.first(2).zip([0.5, 14.44]) { |bar, close| bar.update!(close: close) }
      end
    end

    def look_at(day) = read_price_chart("chart.zoomScale('x', { min: 0, max: #{day} })")

    it "have room for each of them", :aggregate_failures do
      open_comparison
      look_at(114)
      expect(names.map(&:second)).to include("+100.5%")
      expect(past_the_edge).to be <= 0

      visit "/instruments/%5ETNX?range=all&compare_with=%5EIRX"
      price_chart_id
      look_at(1)
      expect(names.map(&:second)).to all(eq("14.44%"))
      expect(past_the_edge).to be <= 0
    end
  end

  context "with lines that end together" do
    let(:growing) { { "AAPL" => 1.0, "MSFT" => 1.01 } }

    it "stand one above the other, inside the chart, each tied to its line", :aggregate_failures do
      open_comparison
      above, below = names.sort_by(&:last)

      expect([above.first, below.first, below.last - above.last]).to match(["MSFT", "AAPL", be >= 28])
      expect(above.last).to be > read_price_chart("chart.chartArea.top") + 14
      expect(tied).to eq("AAPL" => 0)
    end

    context "with the lowest at the bottom of the chart" do
      let(:growing) { { "AAPL" => -0.5, "MSFT" => -0.501 } }

      it "stand above the dates" do
        open_comparison

        expect(names.map(&:last).max).to be < read_price_chart("chart.chartArea.bottom") - 14
      end
    end
  end

  it "are tied to a line that ended early" do
    open_comparison
    read_price_chart("{ chart.data.datasets[1].data.fill(null, 60); chart.update('none') }")

    expect(tied).to match("MSFT" => be > 50)
  end

  it "keep whole characters once cut", :aggregate_failures do
    open_comparison

    20.times do |narrow|
      read_price_chart("{ chart.data.datasets[0].name = 'i'.repeat(#{narrow}) + '🚀'.repeat(30); chart.update('none') }")
      expect(names.map(&:first)).to include(a_string_matching(/\Ai*🚀+…\z/))
      expect(past_the_edge).to be <= 0
    end
  end

  it "take a third row on a chart of up to three lines, and are cut after the last", :aggregate_failures do
    open_comparison
    long = "Taiwan Semiconductor Manufacturing Company Limited Holdings"
    one_more_line = "{ chart.data.datasets.push({ ...chart.data.datasets[1] }); chart.update('none') }"
    read_price_chart("chart.data.datasets[0].name = '#{long}'")
    read_price_chart(one_more_line)
    expect(names.map(&:first)).to include(a_string_matching(/\ATaiwan\nSemiconductor\nManufacturing.*…\z/))

    read_price_chart(one_more_line)
    expect(names.map(&:first)).to include(a_string_matching(/\ATaiwan\nSemiconductor.*…\z/))
    expect(past_the_edge).to be <= 0
  end

  context "with a gain of thousands of percent" do
    let(:growing) { { "AAPL" => 60.0, "MSFT" => 0.1 } }

    after { clear_emulated_width }

    it "stand beside marks in full on a phone" do
      emulate_width(360)
      open_comparison

      expect(marks).to include("0%", "+2,000%")
    end
  end

  describe "in the simulator" do
    before { create(:index, symbol: "^DJI", name: "Dow Jones Industrial Average").then { |index| seed_asset_values(index, days) { |_date, i| { close: 100.0 + i } } } }
    after { clear_emulated_width }

    def simulate(**)
      visit investment_simulations_path(amount: 100, start_date: days.first, end_date: days.last, **)
      price_chart_id
    end

    it "say what was invested and what it became" do
      simulate(asset_symbol: "AAPL")

      expect(names.map { it.first(2) }).to contain_exactly(["Invested", "$600.00"], ["AAPL", a_string_starting_with("$")])
    end

    it "leave most of a phone's width to the chart", :aggregate_failures do
      emulate_width(360)
      simulate(asset_symbol: "^DJI")
      plot, width = plot_and_canvas

      expect(names.map(&:first)).to contain_exactly("Invested", "Dow Jones\nIndustrial\nAverage")
      expect(plot).to be > width * 0.65
    end

    it "count in thousands beside a phone's chart alone", :aggregate_failures do
      simulate(asset_symbol: "AAPL", amount: 10_000)
      expect(marks).to include("$0", "$20,000")

      emulate_width(360)
      simulate(asset_symbol: "AAPL", amount: 10_000)
      expect(marks).to include("$0", "$20K")
      expect(names.map { it.first(2) }).to include(["Invested", "$60,000"])

      simulate(asset_symbol: "AAPL", amount: 10_000_000)
      expect(names.map { it.first(2) }).to include(["Invested", "$60M"])
    end

    it "write each of two currencies with its own symbol", :aggregate_failures do
      Asset.find_by(symbol: "MSFT").update!(currency: "EUR")
      simulate(asset_symbol: "AAPL", comparison_asset_symbol: "MSFT")

      expect(names.map { it.first(2) }).to contain_exactly(%w[Invested 600], ["AAPL", start_with("$")], ["MSFT", start_with("€")])
      expect(under_the_pointer(days.last.iso8601).last).to start_with("MSFT: €")

      emulate_width(360)
      simulate(asset_symbol: "AAPL", comparison_asset_symbol: "MSFT", amount: 10_000_000)
      expect(names.map { it.first(2) }).to include(%w[Invested 60M], ["MSFT", start_with("€").and(end_with("M"))])
    end

    it "have room for a figure in full between two in short form", :aggregate_failures do
      emulate_width(360)
      simulate(asset_symbol: "AAPL", amount: 10_000)
      read_price_chart("{ chart.data.datasets[0].data.splice(-3, 3, 0, 2e6, 888888); chart.update('none') }")

      expect(names.map(&:second)).to include("$888,888")
      expect(past_the_edge).to be <= 0
    end

    context "with two lines at the bottom of the chart and a third just above" do
      before do
        prices = Assets::Value.where(asset: Asset.where(symbol: %w[AAPL MSFT]))
        prices.where(date: Date.new(2026, 5, 29)).update!(close: 385)
        prices.where(date: Date.new(2026, 6, 1)..).update!(close: 1)
      end

      it "stand one above the other" do
        simulate(asset_symbol: "AAPL", comparison_asset_symbol: "MSFT")

        expect(names.map(&:last).sort.each_cons(2).map { |above, below| below - above }).to all(be >= 28)
      end
    end
  end
end
