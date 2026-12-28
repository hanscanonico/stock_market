# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The investment simulator on a phone", :js do
  let(:dates) { (2.years.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) } }

  before do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
    { create(:stock, symbol: "BRK-B", name: "Berkshire Hathaway Inc. Class B") => 500.0,
      create(:crypto, symbol: "BTC-USD", name: "Bitcoin") => 100_000.0 }.each do |asset, price|
      seed_asset_values(asset, dates) { |_date, i| { close: price + i } }
    end
  end

  after { clear_emulated_width }

  def simulate(**params)
    visit investment_simulations_path(asset_symbol: "BRK-B", amount: 9_000, start_date: 1.year.ago.to_date.to_s, **params)
    expect(page).to have_css(".simulation-outcome")
  end

  [{}, { comparison_asset_symbol: "BTC-USD" }].each do |compared|
    it "keeps #{compared.any? ? 'both assets' : 'the figures'} of a French result inside a small screen", :aggregate_failures do
      emulate_width(320)
      simulate(locale: :fr, **compared)

      expect(page_overflow).to eq(0)
      figures = page.evaluate_script(<<~JS)
        [...document.querySelectorAll(".key-figure, .compare-table tr")].map((row) => {
          const boxes = [...row.children].map((part) => part.getBoundingClientRect())
          return { fits: boxes.every((box) => box.right <= innerWidth), cut: row.scrollWidth - row.clientWidth }
        })
      JS
      expect(figures.size).to be >= 4
      expect(figures).to all(eq("fits" => true, "cut" => 0))
    end
  end

  { "monthly" => { 320 => [2, 2], 960 => [4] }, "once" => { 320 => [2, 1], 960 => [3] } }.each do |frequency, layouts|
    it "puts the #{layouts[960].sum} figures by pairs, and in one row on a computer", :aggregate_failures do
      layouts.each do |width, rows|
        emulate_width(width)
        simulate(frequency: frequency)

        figures = all(".key-figure", count: rows.sum).map(&:rect).group_by(&:y).values
        expect(figures.map(&:size)).to eq(rows), "at #{width}"
        ends = find(".key-figures-list").rect.then { |list| list.x + list.width }
        expect(figures.map { |row| row.last.x + row.last.width }).to all(be_within(1).of(ends)), "at #{width}"
      end
    end
  end

  it "shows the whole growth chart inside its card, readable", :aggregate_failures do
    emulate_width(360)
    simulate

    expect(price_plot_height).to be >= 200
    expect(find(".chart-body").rect.then { |body| body.y + body.height })
      .to be <= find(".chart-container").rect.then { |card| card.y + card.height }
  end

  it "asks for a date and an amount in fields that an iPhone doesn't zoom in on" do
    emulate_width(390)
    visit investment_simulations_path

    sizes = page.evaluate_script(<<~JS)
      [...document.querySelectorAll(".simulation-form :is(input, .ts-control)")].map((field) => parseFloat(getComputedStyle(field).fontSize))
    JS
    expect(sizes).to all(be >= 16)
  end
end
