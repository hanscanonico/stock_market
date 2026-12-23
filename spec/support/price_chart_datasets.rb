# frozen_string_literal: true

module PriceChartDatasets
  CHART_JS = 'window.Chart?.getChart(document.querySelector(".chart-body canvas"))'

  def price_chart_id
    page.document.synchronize do
      page.evaluate_script("#{CHART_JS}?.id ?? null") || raise(Capybara::ExpectationNotMet, "no price chart yet")
    end
  end

  # The type each dataset is drawn with: its own, or the chart's.
  def price_chart_types
    page.evaluate_script("((chart) => chart.data.datasets.map((_, i) => chart.getDatasetMeta(i).type))(#{CHART_JS})")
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
