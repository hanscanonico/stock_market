# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A backtest beside the mix that fell as much" do
  def mix_drawn?
    page.document.synchronize do
      shown = page.evaluate_script(<<~JS)
        (() => {
          const chart = window.Chart?.getChart(document.querySelector("#outcome canvas"))
          const index = chart?.data.datasets.findIndex((line) => line.toggle === "same_fall")
          return chart && index >= 0 ? chart.isDatasetVisible(index) : null
        })()
      JS
      shown.nil? ? raise(Capybara::ElementNotFound) : shown
    end
  end

  it "says what the mix made, and draws it only once asked, from the keyboard too", :aggregate_failures, :js do
    visit arena_backtest_path(create(:arena_backtest, :calmer))

    expect(page).to have_css(".arena-verdict-fall", text: "With 40% in the S&P 500 (SPY) and the rest in cash")
    button = find("button[aria-pressed='false']", text: "Draw that mix")
    expect(mix_drawn?).to be(false)

    button.send_keys(:enter)
    expect(page).to have_css("button[aria-pressed='true']", text: "Draw that mix")
    expect(mix_drawn?).to be(true)

    button.send_keys(:space)
    expect(page).to have_css("button[aria-pressed='false']", text: "Draw that mix")
    expect(mix_drawn?).to be(false)
  end
end
