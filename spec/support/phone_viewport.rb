# frozen_string_literal: true

module PhoneViewport
  def emulate_width(width)
    page.driver.browser.execute_cdp(
      "Emulation.setDeviceMetricsOverride", width: width, height: 844, deviceScaleFactor: 1, mobile: true
    )
  end

  # The size of the text chosen in the browser's settings: 16 unless changed.
  def choose_text_size(pixels) = page.driver.browser.execute_cdp("Page.setFontSizes", fontSizes: { standard: pixels })

  def page_overflow = page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")

  # The texts that a field has no room to show whole, beside what the browser keeps of it for itself, in ems.
  def cut_texts(field, texts, kept: 0)
    field.evaluate_script(<<~JS, texts, kept)
      ((texts, kept) => {
        const { font, fontSize, paddingLeft, paddingRight } = getComputedStyle(this)
        const room = this.clientWidth - parseFloat(paddingLeft) - parseFloat(paddingRight) - kept * parseFloat(fontSize)
        const pen = Object.assign(document.createElement("canvas").getContext("2d"), { font })
        return texts.filter((text) => pen.measureText(text).width > room)
      })(...arguments)
    JS
  end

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
