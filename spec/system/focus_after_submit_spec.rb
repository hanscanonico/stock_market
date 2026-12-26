# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The keyboard focus after a form is sent", :js do
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  before do
    driven_by(:selenium_chrome_headless)
    seed_asset_values(stock, (1..60).map { |i| i.days.ago.to_date }) { { close: 100.0 } }
  end

  it "stays on Apply, then on the date where Enter is pressed", :aggregate_failures do
    visit instrument_path("AAPL")
    open_chart_settings
    fill_in "start_date", with: 30.days.ago.to_date
    wait_for_turbo { find_button("Apply").send_keys(:enter) }
    expect(page).to have_css("#apply-period:focus")

    wait_for_turbo { find_field("end_date").send_keys(:enter) }
    expect(page).to have_field("end_date", focused: true)
  end

  it "stays on Calculate, then on the amount", :aggregate_failures do
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: 30.days.ago.to_date, end_date: 2.days.ago.to_date)
    wait_for_turbo { find_button("Calculate").send_keys(:enter) }
    expect(page).to have_css("#calculate:focus")

    fill_in "amount", with: "250"
    wait_for_turbo { find_field("amount").send_keys(:enter) }
    expect(page).to have_field("amount", with: "250", focused: true)
    page.active_element.send_keys("0")
    expect(page).to have_field("amount", with: "2500")
  end

  it "goes from Calculate to the way on after a guest's last simulation of the day" do
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: 30.days.ago.to_date)
    [200, 300, 400, 500].each do |amount|
      fill_in "amount", with: amount
      wait_for_turbo { find_button("Calculate").send_keys(:enter) }
    end

    expect(page).to have_link("Sign up to run as many as you like", focused: true)
  end

  it "stays on Scan, outside the results that it changes", :aggregate_failures do
    login_as(create(:user, :pro), scope: :user)
    visit screeners_path(indicator_kind: "sma", period: 14, output: "value", comparator: "is_above", threshold: 200)
    fill_in "threshold", with: "1"
    find_button("Scan").send_keys(:enter)

    expect(page).to have_css("#screener_results", text: "AAPL")
    expect(page).to have_css("[value='Scan']:focus")
  end

  it "sends the form once, however often it is pressed before the answer", :aggregate_failures do
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: 30.days.ago.to_date)
    answers = Queue.new
    allow(Investments::SimulationPage).to receive(:build).and_wrap_original do |build, **options|
      answers.pop
      build.call(**options)
    end
    page.execute_script("window.sent = 0; addEventListener('turbo:submit-start', () => window.sent++)")
    find_button("Calculate").send_keys(:enter)
    expect(page).to have_css("#calculate[aria-disabled]:focus", style: { opacity: "0.5" })

    page.active_element.send_keys(:enter)
    find_field("amount").send_keys(:enter)
    expect(page.evaluate_script("window.sent")).to eq(1)

    wait_for_turbo { answers << true }
    expect(page).to have_button("Calculate")
  ensure
    answers&.close
  end

  # Safari gives a button no focus on a click, as here.
  it "does not go back to a date left for a click on Apply", :aggregate_failures do
    visit instrument_path("AAPL", start_date: 40.days.ago.to_date)
    hold_the_next_answer
    find_field("start_date").send_keys(:enter)
    wait_for_turbo { page.execute_script("document.activeElement.blur(); document.getElementById('apply-period').click()") }

    expect(page).to have_button("Apply")
    expect(page.evaluate_script("document.activeElement === document.body")).to be(true)
  end

  it "stays on Apply if an indicator arrives before the answer" do
    user = create(:user)
    user.chart_preferences.create!(asset_id: stock.id, enabled_indicators: [{ "kind" => "rsi", "position" => 0, "params" => {} }])
    login_as(user, scope: :user)
    visit instrument_path("AAPL", start_date: 40.days.ago.to_date)
    expect(page).to have_css("#indicator_rsi_settings[complete]")
    hold_the_next_answer
    find_button("Apply").send_keys(:enter)
    page.evaluate_async_script(<<~JS)
      const frame = document.getElementById("indicator_rsi_settings"), done = arguments[0]
      frame.addEventListener("turbo:frame-render", () => done(), { once: true })
      frame.reload()
    JS
    wait_for_turbo { page.execute_script("answer()") }

    expect(page).to have_css("#apply-period:focus")
  end

  def hold_the_next_answer
    page.execute_script(<<~JS)
      addEventListener("turbo:before-fetch-request", (event) => {
        event.preventDefault()
        window.answer = event.detail.resume
      }, { once: true })
    JS
  end
end
