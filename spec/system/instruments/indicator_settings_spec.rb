# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Changing an indicator's settings with the keyboard", :js do
  before do
    driven_by(:selenium_chrome_headless)
    stock = create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD")
    seed_asset_values(stock, (0..99).map { |i| i.days.ago.to_date }) do |_date, i|
      { close: 150.0 + (i % 10), open: 149.0, high: 155.0 + (i % 10), low: 145.0 + (i % 10) }
    end
  end

  def hold_the_next_answer
    page.execute_script(<<~JS)
      addEventListener("turbo:before-fetch-request", (event) => {
        event.preventDefault()
        window.letItGo = event.detail.resume
      }, { once: true })
    JS
  end

  def expect_a_new_drawing(kind)
    controls = "#indicator_#{kind} [data-controller=indicator]"
    before = find(controls)["data-indicator-datasets-value"]
    yield
    expect(page).to have_css(controls) { |answer| answer["data-indicator-datasets-value"] != before }
  end

  it "keeps what is typed in the next field while the chart is drawn again", :aggregate_failures do
    visit instrument_path("AAPL", ichimoku_enabled: 1)
    hold_the_next_answer
    fill_in("ichimoku_params[tenkan]", with: "12").send_keys(:tab)
    find_field("ichimoku_params[kijun]", focused: true).send_keys([:control, "a"], "30")
    expect_a_new_drawing("ichimoku") { page.execute_script("letItGo()") }

    expect(page).to have_field("ichimoku_params[tenkan]", with: "12")
    expect(page).to have_field("ichimoku_params[kijun]", with: "30", focused: true)

    expect_a_new_drawing("ichimoku") { find_field("ichimoku_params[kijun]").send_keys(:tab) }
    expect(page).to have_field("ichimoku_params[kijun]", with: "30")
    expect(page).to have_field("ichimoku_params[senkou_b]", focused: true)
  end

  it "shows the value used in place of one the indicator cannot use" do
    visit instrument_path("AAPL", ichimoku_enabled: 1)
    expect_a_new_drawing("ichimoku") { fill_in("ichimoku_params[tenkan]", with: "12.7").send_keys(:enter) }

    expect(page).to have_field("ichimoku_params[tenkan]", with: "12", focused: true)
  end

  it "stays on the period just ticked" do
    visit instrument_path("AAPL", sma_periods: [20])
    expect_a_new_drawing("sma") { find_field("50", visible: :all).send_keys(:space) }

    expect(page).to have_field("50", checked: true, focused: true, visible: :all)
  end

  it "says which indicator a group of periods belongs to" do
    visit instrument_path("AAPL", sma_periods: [20], rsi_periods: [14])

    groups = %w[sma rsi].map { |kind| find("#indicator_#{kind} .indicator-settings form").native }
    expect(groups.map { |group| [group.aria_role, group.accessible_name] })
      .to eq([["group", "Moving Averages (SMA)"], ["group", "Relative Strength Index (RSI)"]])
  end

  it "hides the plot of an indicator left without a period, until it has one again", :aggregate_failures do
    visit instrument_path("AAPL", rsi_periods: [14])
    expect(page).to have_drawn_pane("rsi")

    find_field("14", visible: :all).send_keys(:space)
    expect(page).to have_css("#indicator_rsi .indicator-plot", visible: :hidden)

    find_field("14", visible: :all).send_keys(:space)
    expect(page).to have_css("#indicator_rsi .indicator-plot").and have_drawn_pane("rsi")
  end
end
