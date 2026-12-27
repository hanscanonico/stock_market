# frozen_string_literal: true

module PriceChartDatasets
  CHART_JS = 'window.Chart?.getChart(document.querySelector(":is(.chart-body, .arena-chart) canvas"))'

  def price_chart_id = read_price_chart("chart.id")

  # Waits for the chart, drawn after the page; the array tells a null or false value from no chart.
  def read_price_chart(script)
    page.document.synchronize do
      read = page.evaluate_script("((chart) => chart && [((chart) => #{script})(chart)])(#{CHART_JS})")
      read ? read.first : raise(Capybara::ExpectationNotMet, "no price chart yet")
    end
  end

  # The date, then a line for each price.
  def under_the_pointer(day)
    read_price_chart(<<~JS)
      {
        const index = chart.data.labels.indexOf("#{day}")
        chart.tooltip.setActiveElements([], { x: 0, y: 0 })
        chart.tooltip.setActiveElements(chart.data.datasets.map((_, datasetIndex) => ({ datasetIndex, index })), { x: 0, y: 0 })
        return [...chart.tooltip.title, ...chart.tooltip.body.flatMap(({ lines }) => lines)]
      }
    JS
  end

  def name_under_the_pointer(day) = under_the_pointer(day).first

  # Each text with its place: [text, x, y].
  def written_on_the_chart
    read_price_chart(<<~JS)
      {
        const texts = []
        const { ctx } = chart
        ctx.fillText = (text, x, y) => texts.push([text, x, y])
        chart.draw()
        delete ctx.fillText
        chart.draw()
        return texts
      }
    JS
  end

  # A pane's canvas is on the page before anything is drawn on it.
  def have_drawn_pane(kind)
    have_css("#indicator_#{kind} canvas") { |canvas| page.evaluate_script("Boolean(window.Chart?.getChart(arguments[0]))", canvas) }
  end

  def record_page_errors
    page.execute_script(<<~JS)
      window.pageErrors = []
      window.addEventListener("error", (event) => window.pageErrors.push(event.message))
      const error = console.error.bind(console)
      console.error = (...args) => { window.pageErrors.push(args.map(String).join(" ")); error(...args) }
    JS
  end

  def page_errors = page.evaluate_script("window.pageErrors")
end

RSpec::Matchers.define :draw_price_chart_datasets do |*expected|
  chain(:on_a_chart_other_than) { |chart_id| @stale_chart_id = chart_id }

  match do |page|
    page.document.synchronize do
      @drawn = page.evaluate_script(<<~JS, @stale_chart_id)
        ((staleId) => {
          const chart = #{PriceChartDatasets::CHART_JS}
          return chart && chart.id !== staleId ? chart.data.datasets.map((d) => d.label) : null
        })(arguments[0])
      JS
      @drawn&.sort == expected.sort || raise(Capybara::ExpectationNotMet)
    end
  rescue Capybara::ExpectationNotMet
    false
  end

  failure_message { "expected the price chart to draw #{expected.sort.inspect}, it drew #{@drawn&.sort.inspect}" }
end

RSpec.configure do |config|
  config.include PriceChartDatasets, type: :system
end
