# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A contrast theme of the system", :js do
  let(:dates) { (13.months.ago.to_date..Date.yesterday).to_a }

  before do
    seed_asset_values(create(:stock, symbol: "AAPL", name: "Apple Inc."), dates) { |_, i| { close: 100 + i, high: 101 + i, low: 99 + i } }
    accept_cookie_consent
  end

  # Selenium reuses one browser across examples.
  after { emulate({}) }

  def emulate(features, media: "")
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", media: media, features: features.map { |name, value| { name:, value: } })
  end

  def choose_contrast(scheme, **) = emulate({ "forced-colors" => "active", "prefers-color-scheme" => scheme }, **)

  def style(element, property, part = nil)
    element.evaluate_script("getComputedStyle(this, arguments[1])[arguments[0]]", property, part)
  end

  # The system's own color, as the browser gives it.
  def system_color(name)
    evaluate_script(<<~JS, name)
      (() => {
        const sample = document.body.appendChild(document.createElement("i"))
        sample.style = `forced-color-adjust: none; color: ${arguments[0]}`
        const color = getComputedStyle(sample).color
        sample.remove()
        return color
      })()
    JS
  end

  # One of each, on a page that has none of them.
  def chosen_options
    {
      "a period" => '<a href="#" class="returns-cell" aria-current="true"><b>1Y</b></a>',
      "a kind of chart" => '<button class="btn btn-outline active">Line</button>',
      "a period of the live chart" => '<button class="chart-period" aria-pressed="true">1 day</button>',
      "a category" => '<button class="category-pill category-pill-active">Stocks</button>',
      "a tab" => '<a href="#" class="tab-link" aria-current="page">Results</a>',
      "a page of a list" => '<a href="#" class="pager-number" aria-current="page">2</a>',
      "a ready strategy" => '<a href="#" class="arena-template" aria-current="true"><b>Dip</b></a>',
      "a search result" => '<a href="#" class="quick-search-option" aria-selected="true"><b>AAPL</b></a>',
      "an indicator" => '<label class="indicator-chip"><input type="checkbox" checked><span class="indicator-chip-face">RSI</span></label>',
      "a line of a picker" => '<div class="ts-wrapper"><div class="ts-dropdown"><a href="#" class="option active"><b>QQQ</b></a></div></div>'
    }
  end

  def drawn(markup)
    evaluate_script(<<~JS, markup)
      (() => {
        const box = document.querySelector("main").appendChild(document.createElement("div"))
        box.innerHTML = arguments[0]
        const [option, words] = [box.querySelector("[aria-current], [aria-pressed], [aria-selected], .active, .category-pill-active, .indicator-chip-face"), box.querySelector("b")]
        box.querySelector("a, button, input").focus()
        const { backgroundColor, color, outlineColor, outlineStyle, outlineOffset } = getComputedStyle(option)
        const drawn = { background: backgroundColor, words: [...new Set([color, getComputedStyle(words || option).color])], ring: outlineStyle !== "none" && outlineColor, offset: parseFloat(outlineOffset) }
        box.remove()
        return drawn
      })()
    JS
  end

  def dark_drawings? = evaluate_script("document.documentElement.dataset.theme === 'dark'")

  it "draws the charts for a black page, whatever the footer's choice", :aggregate_failures do
    choose_contrast("dark")
    visit instrument_path("AAPL")

    expect(dark_drawings?).to be(true)
    expect(style(find(".chart-container canvas", match: :first), "filter")).to include("invert(1)")
    expect(page).to have_no_button("Dark mode").and have_no_button("Light mode")

    execute_script("window.dispatchEvent(new StorageEvent('storage', { key: 'theme' }))")
    expect(dark_drawings?).to be(true)
  end

  it "draws them for a white page, even for a reader of the dark version", :aggregate_failures do
    visit about_path
    click_on "Dark mode"
    choose_contrast("light")
    visit instrument_path("AAPL")

    expect(dark_drawings?).to be(false)
    expect(style(find(".chart-container canvas", match: :first), "filter")).to eq("none")
  end

  it "keeps the chosen period and the chosen kind of chart apart from the others", :aggregate_failures do
    choose_contrast("dark")
    visit instrument_path("AAPL")

    [find(".returns-cell[aria-current]"), find("button.btn-outline.active", text: "Line")].each do |chosen|
      expect(style(chosen, "backgroundColor")).to eq(system_color("Highlight"))
      expect(style(chosen, "color")).to eq(system_color("HighlightText"))
    end
    expect(style(find(".returns-cell[aria-current] .returns-label"), "color")).to eq(system_color("HighlightText"))
    expect(style(find(".returns-cell[aria-current] .returns-value"), "color")).to eq(system_color("HighlightText"))
    expect(style(find("button.btn-outline", text: "Candles"), "backgroundColor")).not_to eq(system_color("Highlight"))
  end

  it "marks every kind of chosen option, and shows the focus on it", :aggregate_failures do
    choose_contrast("dark")
    visit about_path
    marked = { "background" => system_color("Highlight"), "words" => [system_color("HighlightText")], "ring" => system_color("HighlightText") }

    chosen_options.each do |kind, markup|
      option = drawn(markup)
      expect(option.except("offset")).to eq(marked), "#{kind}: #{option}"
      expect(option["offset"]).to be_negative, "the ring of #{kind} is outside it"
    end
  end

  it "gives a button that reads like a link the colour of the links beside it" do
    choose_contrast("dark")
    visit about_path

    expect(style(find_button("Cookie settings"), "color")).to eq(system_color("LinkText")).and eq(style(find_link("Privacy", exact: true), "color"))
  end

  it "leaves the highlight out of a printed page" do
    choose_contrast("light", media: "print")
    visit instrument_path("AAPL")

    expect(style(find(".returns-cell[aria-current]"), "backgroundColor")).not_to eq(system_color("Highlight"))
  end

  it "shows which field the keyboard is in", :aggregate_failures do
    choose_contrast("dark")
    visit investment_simulations_path
    list = find("select[name='frequency']")

    expect(style(list, "outlineStyle")).to eq("none")
    list.execute_script("this.focus()")
    expect(style(list, "outlineStyle")).to eq("solid")
    expect(style(list, "outlineColor")).to eq(system_color("Highlight"))

    find(".ts-control", match: :first).click
    expect(style(find(".ts-wrapper.focus .ts-control"), "outlineStyle")).to eq("solid")
  end

  it "keeps the disc and the ring that tell two compared assets apart", :aggregate_failures do
    seed_asset_values(create(:stock, symbol: "MSFT", name: "Microsoft"), dates) { |_, i| { close: 300 + i } }
    choose_contrast("dark")
    visit instrument_path("AAPL", compare_with: "MSFT")

    { ".returns-note" => "CanvasText", ".returns-cell[aria-current]" => "HighlightText" }.each do |place, color|
      disc, ring = find(place).all(".compared-mark", count: 2).to_a
      expect(style(disc, "backgroundColor", "::before")).to eq(system_color(color))
      expect(style(ring, "backgroundColor", "::before")).to eq("rgba(0, 0, 0, 0)")
      expect(style(ring, "borderTopColor", "::before")).to eq(system_color(color))
    end
  end

  it "keeps them at the ends of a small chart's lines", :aggregate_failures do
    choose_contrast("dark")
    visit about_path
    execute_script(<<~JS)
      document.querySelector("main").insertAdjacentHTML("beforeend",
        `<ul class="pair-chart-names">${'<li><span class="compared-mark"></span></li>'.repeat(2)}</ul>`)
    JS
    disc, ring = all(".pair-chart-names .compared-mark", count: 2, visible: :all).to_a

    expect([disc, ring].map { |mark| style(mark, "borderTopColor", "::before") }).to all(eq(system_color("CanvasText")))
    expect(style(disc, "backgroundColor", "::before")).to eq(system_color("CanvasText"))
    expect(style(ring, "backgroundColor", "::before")).not_to eq(system_color("CanvasText"))
  end

  it "keeps in the legend of a small chart the colours and the dashes of its lines", :aggregate_failures do
    seed_asset_values(create(:etf, symbol: "SPY"), dates) { |_, i| { open: 100 + i, close: 100 + i, high: 101 + i, low: 99 + i } }
    choose_contrast("dark")
    visit "/overnight-returns"
    keys = all(".growth-chart .small-chart-legend > span").drop(1)
    lines = all(".growth-chart path").to_a

    colors = keys.map { |key| style(key, "borderTopColor", "::before") }
    expect(colors).to eq(lines.map { |line| style(line, "stroke") })
    expect(colors.uniq.size).to eq(3)
    expect(keys.map { |key| style(key, "borderTopStyle", "::before") }).to eq(%w[solid dashed solid])
    expect(lines.map { |line| style(line, "strokeDasharray") == "none" }).to eq([true, false, true])
  end

  it "follows a contrast theme switched on, changed and switched off while the page is open", :aggregate_failures do
    visit about_path
    { %w[active dark] => true, %w[active light] => false, %w[none dark] => false }.each do |(contrast, scheme), dark|
      emulate({ "forced-colors" => contrast, "prefers-color-scheme" => scheme })
      expect(page).to have_css(dark ? "html[data-theme='dark']" : "html:not([data-theme])", visible: :all)
    end
    expect(page).to have_button("Dark mode")
  end

  it "shows the section of the menu and where the price stands in its range", :aggregate_failures do
    choose_contrast("dark")
    visit instrument_path("AAPL")
    track = find(".price-range-track", match: :first)

    expect(style(track, "backgroundColor")).to eq(system_color("CanvasText"))
    expect(style(track, "backgroundColor", "::after")).to eq(system_color("Highlight"))

    visit screeners_path
    expect(style(find(".navbar-link.active"), "backgroundColor", "::after")).to eq(system_color("Highlight"))
    expect(style(find(".navbar-link.active"), "borderBottomColor")).to eq(system_color("Highlight"))
  end
end
