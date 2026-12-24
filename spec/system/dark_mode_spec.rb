# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Dark mode", :js do
  before { driven_by(:selenium_chrome_headless) }

  def page_color = page.evaluate_script("getComputedStyle(document.body).backgroundColor")

  def style_of(css, property)
    page.evaluate_script("getComputedStyle(document.querySelector(arguments[0]))[arguments[1]]", css, property)
  end

  def before_each_page(script)
    added = page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source: script)
    yield
  ensure
    page.driver.browser.execute_cdp("Page.removeScriptToEvaluateOnNewDocument", identifier: added["identifier"])
  end

  let(:cream) { "rgb(242, 239, 232)" }
  let(:dark) { "rgb(20, 19, 15)" }

  it "is chosen in the footer and holds from page to page until the light one is back", :aggregate_failures do
    visit about_path
    expect(page_color).to eq(cream)

    click_on "Dark mode"
    expect(page).to have_button("Light mode").and have_no_button("Dark mode")
    expect(page_color).to eq(dark)

    within("footer") { click_on "Support" }
    expect(page).to have_css("h1", text: "Need help?")
    expect(page_color).to eq(dark)

    visit "/fr/about"
    expect(page_color).to eq(dark)
    click_on "Mode clair"
    expect(page_color).to eq(cream)

    visit about_path
    expect(page).to have_button("Dark mode")
    expect(page_color).to eq(cream)
  end

  it "is there before the page is painted" do
    visit about_path
    click_on "Dark mode"
    # The body appears after the head has run: a choice applied later would find it light.
    before_each_page(<<~JS) { visit support_path }
      new MutationObserver((_, watch) => {
        if (!document.body) return
        window.themeAtFirst = document.documentElement.dataset.theme
        watch.disconnect()
      }).observe(document, { childList: true, subtree: true })
    JS

    expect(page.evaluate_script("window.themeAtFirst")).to eq("dark")
  end

  it "goes without a browser that refuses its storage", :aggregate_failures do
    before_each_page(<<~JS) { visit about_path }
      Object.defineProperty(window, "localStorage", { get() { throw new DOMException("refused", "SecurityError") } })
    JS
    click_on "Dark mode"

    expect(page).to have_button("Light mode")
    expect(page_color).to eq(dark)
  end

  it "reaches the charts, the footer and what is typed in the comparison field", :aggregate_failures do
    stock = create(:stock, symbol: "AAPL", name: "Apple", currency: "USD")
    seed_asset_values(stock, [2.days.ago.to_date, 1.day.ago.to_date]) { { close: 100 } }
    visit instrument_path("AAPL")
    click_on "Dark mode"

    expect(page).to have_css(".ts-control")
    expect(style_of("canvas", "filter")).to eq("invert(1) hue-rotate(180deg)")
    expect(style_of(".site-footer", "backgroundColor")).to eq("rgb(13, 12, 10)")
    expect(style_of(".ts-control", "backgroundColor")).to eq("rgb(29, 27, 23)")
    expect(style_of(".ts-control input", "color")).to eq("rgb(242, 239, 232)")
  end

  it "leaves the printed page light" do
    visit about_path
    click_on "Dark mode"
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", media: "print")

    expect(page_color).to eq(cream)
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", media: "")
  end
end
