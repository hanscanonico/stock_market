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

  def seed_apple
    create(:stock, symbol: "AAPL", name: "Apple", currency: "USD").tap do |stock|
      seed_asset_values(stock, [2.days.ago.to_date, 1.day.ago.to_date]) { { close: 100 } }
    end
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

  it "follows the choice made in another tab", :aggregate_failures do
    visit about_path
    page.execute_script(<<~JS)
      localStorage.setItem("theme", "dark")
      window.dispatchEvent(new StorageEvent("storage", { key: "theme" }))
    JS
    expect(page).to have_button("Light mode")
    expect(page_color).to eq(dark)

    # What a page brought back by the browser's Back button hears.
    page.execute_script(<<~JS)
      localStorage.removeItem("theme")
      window.dispatchEvent(new PageTransitionEvent("pageshow", { persisted: true }))
    JS
    expect(page).to have_button("Dark mode")
    expect(page_color).to eq(cream)
  end

  it "reaches the fields of the simulator and leaves its light ones alone", :aggregate_failures do
    visit investment_simulations_path
    expect(style_of(".custom-amount-input", "backgroundColor")).to eq("rgb(255, 255, 255)")
    click_on "Dark mode"

    # Waits for the end of its transition.
    expect(page).to have_css(".custom-amount-input", style: { "background-color" => "rgba(29, 27, 23, 1)",
                                                              "color" => "rgba(242, 239, 232, 1)" })
  end

  it "reaches the arrows of the menus and an asset picked in a list", :aggregate_failures do
    seed_apple
    login_as(create(:user), scope: :user)
    visit new_arena_backtest_path(template: "golden_cross", config: { symbols: %w[AAPL] })
    click_on "Dark mode"
    find("#config_symbols + .ts-wrapper .item").click

    expect(page).to have_css(".multi .item.active")
    expect(style_of(".multi .item.active", "backgroundColor")).to eq("rgb(102, 97, 87)")
    expect(style_of(".multi .item.active", "color")).to eq("rgb(242, 239, 232)")
    expect(style_of("select.form-select", "backgroundImage")).to include("stroke='%23AFAA9F'")
  end

  it "reaches the charts, their dots, the footer and what is typed in the comparison field", :aggregate_failures do
    user = create(:user)
    user.chart_preferences.create!(
      asset: seed_apple, enabled_indicators: [{ "kind" => "sma", "position" => 0, "params" => { "periods" => [20] } }]
    )
    login_as(user, scope: :user)
    visit instrument_path("AAPL")
    click_on "Dark mode"
    open_chart_settings

    expect(page).to have_css(".ts-control").and have_css(".indicator-color-dot")
    expect(style_of("canvas", "filter")).to eq("invert(1) hue-rotate(180deg)")
    expect(style_of(".indicator-color-dot", "filter")).to eq("invert(1) hue-rotate(180deg)")
    expect(style_of(".site-footer", "backgroundColor")).to eq("rgb(13, 12, 10)")
    # Waits for the end of its transition.
    expect(page).to have_css(".ts-control", style: { "background-color" => "rgba(29, 27, 23, 1)" })
    expect(style_of(".ts-control input", "color")).to eq("rgb(242, 239, 232)")
    page.execute_script("document.getElementById('compare_with-ts-control').focus()")
    find_by_id("compare_with-ts-control").send_keys(:escape)
    expect(page).to have_css(".ts-wrapper.focus:not(.dropdown-active)")
    expect(style_of(".ts-control", "backgroundColor")).to eq("rgb(29, 27, 23)")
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
