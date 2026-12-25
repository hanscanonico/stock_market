# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Text contrast", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:dates) { (3.weeks.ago.to_date..Time.zone.yesterday).select(&:on_weekday?) }

  before do
    driven_by(:selenium_chrome_headless)
    seed_asset_values(stock, dates) { |_date, i| { close: 150.0 + i } }
  end

  # The surface is the nearest ancestor that paints a background.
  def contrast_of(selector, part: nil)
    text, surface = page.evaluate_script(<<~JS)
      (() => {
        const channels = (color) => color.match(/[\\d.]+/g).map(Number)
        const text = document.querySelector("#{selector}")
        let surface = text
        while (channels(getComputedStyle(surface).backgroundColor)[3] === 0) surface = surface.parentElement
        const ink = getComputedStyle(text, #{part.to_json})
        const [color, paper] = [ink.color, getComputedStyle(surface).backgroundColor].map(channels)
        const alpha = (color[3] ?? 1) * ink.opacity
        return [paper.map((channel, i) => (alpha * color[i]) + ((1 - alpha) * channel)), paper].map((c) => c.slice(0, 3))
      })()
    JS
    ColorContrast.ratio(text, surface)
  end

  it "keeps the smallest text readable on the page and in the footer", :aggregate_failures do
    visit instrument_path(symbol: stock.symbol)

    expect(page).to have_css(".asset-price-meta")
    expect(contrast_of(".asset-price-meta")).to be >= ColorContrast::AA_TEXT
    expect(contrast_of(".footer-copyright")).to be >= ColorContrast::AA_TEXT
  end

  it "keeps the closing date readable on the asset table" do
    visit root_path

    expect(page).to have_css(".asset-table-price-date")
    expect(contrast_of(".asset-table-price-date")).to be >= ColorContrast::AA_TEXT
  end

  it "keeps the hints inside empty fields readable", :aggregate_failures do
    { root_path => ".navbar-search-field", new_user_session_path => "main .form-input[placeholder]" }.each do |path, field|
      visit path

      expect(page).to have_css(field)
      expect(contrast_of(field, part: "::placeholder")).to be >= ColorContrast::AA_TEXT, path
    end
  end

  def point_at(selector)
    button = find(selector, match: :first)
    resting = button.style("background-color")
    button.hover
    expect(page).to have_no_css(selector, style: resting)
    button.execute_script("this.getAnimations().forEach((transition) => transition.finish())")
    button
  end

  it "keeps the words of a button readable under the pointer", :aggregate_failures do
    visit root_path

    %w[a.btn-primary a.btn-accent].each do |selector|
      button = point_at(selector)

      expect(contrast_of(selector)).to be >= ColorContrast::AA_TEXT, selector
      expect(button).to match_style("text-decoration-line" => "none")
    end
  end

  it "keeps the way to Pro readable in the account menu, under the pointer too", :aggregate_failures do
    login_as(create(:user), scope: :user)
    visit root_path
    find(".navbar-dropdown-trigger").click

    expect(page).to have_css(".btn-upgrade")
    expect(contrast_of(".btn-upgrade")).to be >= ColorContrast::AA_TEXT
    point_at(".btn-upgrade")
    expect(contrast_of(".btn-upgrade")).to be >= ColorContrast::AA_TEXT
  end

  def show_sample(classes, form: "")
    page.execute_script(<<~JS, form, classes)
      document.querySelector("#sample")?.parentElement.remove()
      document.querySelector("main").insertAdjacentHTML("afterbegin", `<div class="${arguments[0]}"><p id="sample" class="${arguments[1]}">Warning</p></div>`)
    JS
  end

  it "keeps every notice on amber readable", :aggregate_failures do
    visit root_path

    ["alert alert-warning", "form-notice form-notice-warning", "text-warning", "toast toast-warning"].each do |classes|
      show_sample(classes)
      expect(contrast_of("#sample")).to be >= ColorContrast::AA_TEXT, classes
    end
    show_sample("form-notice", form: "auth-form")
    expect(contrast_of("#sample")).to be >= ColorContrast::AA_TEXT, "the sign-in page's"
  end

  # Browsers differ here: Chrome's own hint color passes, and Safari's doesn't.
  it "leaves no hint in the browser's own color", :aggregate_failures do
    { investment_simulations_path => "#asset_symbol-ts-control",
      instrument_path(symbol: stock.symbol) => ".indicator-picker-search-input" }.each do |path, field|
      visit path

      expect(page).to have_css(field, visible: :all)
      hint, faint = page.evaluate_script(<<~JS)
        (() => {
          const sample = document.body.appendChild(document.createElement("i"))
          sample.style.color = "var(--ink-faint)"
          return [getComputedStyle(document.querySelector("#{field}"), "::placeholder"), getComputedStyle(sample)].map((style) => style.color)
        })()
      JS
      expect(hint).to eq(faint), path
    end
  end
end
