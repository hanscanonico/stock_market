# frozen_string_literal: true

module PhoneViewport
  def emulate_width(width)
    page.driver.browser.execute_cdp(
      "Emulation.setDeviceMetricsOverride", width: width, height: 844, deviceScaleFactor: 1, mobile: true
    )
  end

  def page_overflow = page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")

  def price_plot_height
    page.document.synchronize do
      height = page.evaluate_script(
        "window.Chart?.getChart(document.querySelector('.chart-body canvas'))?.chartArea?.height ?? null"
      )
      raise Capybara::ExpectationNotMet, "the price chart has not drawn" unless height

      height
    end
  end

  def clear_emulated_width = page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")

  def touch_screen(enabled) = page.driver.browser.execute_cdp("Emulation.setTouchEmulationEnabled", enabled: enabled)
end

RSpec.configure do |config|
  config.include PhoneViewport, type: :system
end
