# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator Alerts", :js do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  before do
    login_as(user, scope: :user)
    accept_cookie_consent
  end

  describe "creating a single-metric alert (EMA)" do
    it "redirects to the index and shows the new alert" do
      visit new_indicator_alert_path(asset_id: stock.id)

      select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_field("indicator_alert[period]", with: "50") # its usual one
      fill_in "indicator_alert[period]", with: "9"

      select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "100"

      click_button I18n.t("alerts.form.save")

      expect(page).to have_current_path(indicator_alerts_path)
      expect(page).to have_text("EMA (9)")
    end
  end

  describe "creating a multi-metric alert (MACD)" do
    it "shows the line picker and creates the alert" do
      visit new_indicator_alert_path(asset_id: stock.id)

      select I18n.t("assets.show.macd.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_select("indicator_alert[output]")

      select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "0"

      click_button I18n.t("alerts.form.save")

      expect(page).to have_current_path(indicator_alerts_path)
      expect(page).to have_text("MACD")
    end
  end

  describe "the preview of the alert" do
    include_context "with live quotes"

    after { clear_emulated_width }

    before do
      travel_to(Time.utc(2026, 12, 23, 17))
      seed_closes_of(stock)
    end

    def seed_closes_of(asset)
      days = (0...450).map { |ago| Date.new(2026, 12, 22) - ago }.reverse
      seed_asset_values(asset, days) { |_date, i| { close: i == 440 ? 130 : 90 } }
      asset.refresh_price_cache!
    end

    def top_of_the_button = page.evaluate_script("document.querySelector('.alert-form [type=submit]').getBoundingClientRect().top + scrollY")

    it "follows the form as it is filled in", :aggregate_failures do
      visit new_indicator_alert_path(asset_id: stock.id)
      expect(page).to have_css("#alert_preview", text: "Apple Inc.")

      select I18n.t("assets.show.sma.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_css("#alert_preview", text: "On Dec 22, 2026: SMA (50) at 90.8")

      select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "90.5"
      expect(page).to have_css("#alert_preview", text: "At the closes of the past year, this condition came true once, on Dec 13, 2026.")

      find(".condition-chart .chart-reader").hover
      expect(page).to have_css(".condition-chart .chart-reading", text: /2026 · \$90\.00 · SMA \(50\) 90\z/)

      frame_address = find_by_id("alert_preview")["src"]
      fill_in "indicator_alert[cooldown_hours]", with: "48"
      sleep 0.5
      expect(find_by_id("alert_preview")["src"]).to eq(frame_address)

      fill_in "indicator_alert[threshold]", with: ""
      expect(page).to have_no_css("#alert_preview", text: "came true once")
      expect(page).to have_css("#alert_preview", text: "SMA (50) at 90.8").and have_css("#alert_preview", text: "Complete the condition")
    end

    it "saves an alert that goes off once, whatever was left in the hours it hides", :aggregate_failures do
      ["", "999"].each do |left|
        visit new_indicator_alert_path(asset_id: stock.id)
        select I18n.t("assets.show.sma.title"), from: "indicator_alert[indicator_kind]"
        select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
        fill_in "indicator_alert[threshold]", with: "91"
        fill_in "indicator_alert[cooldown_hours]", with: left
        uncheck "indicator_alert[repeat]"
        click_button I18n.t("alerts.form.save")

        expect(page).to have_current_path(indicator_alerts_path)
        expect(IndicatorAlert.sole).to have_attributes(repeat: false, cooldown_hours: 24)
        IndicatorAlert.destroy_all
      end
    end

    it "gives the hours back with the repeat", :aggregate_failures do
      visit new_indicator_alert_path(asset_id: stock.id)
      uncheck "indicator_alert[repeat]"
      expect(page).to have_no_field("indicator_alert[cooldown_hours]")
      check "indicator_alert[repeat]"
      expect(page).to have_field("indicator_alert[cooldown_hours]", with: "24", disabled: false)
    end

    it "doesn't move the button of a phone as its lines come", :aggregate_failures do
      seed_closes_of(create(:index, symbol: "^GSPC", name: "S&P 500"))
      emulate_width(390)
      visit new_indicator_alert_path
      select I18n.t("assets.show.sma.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_css(".ts-control").and have_css("#alert_preview", text: "S&P 500").and have_css("#alert_preview", text: "SMA (50) at 90.8")
      top = top_of_the_button

      find(".ts-control").click
      find(".ts-dropdown .option", text: "AAPL").click
      expect(page).to have_css("#alert_preview", text: "Apple Inc.").and have_css("#alert_preview", text: "Complete the condition")
      expect(top_of_the_button).to eq(top)

      select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "90.5"
      expect(page).to have_css("#alert_preview", text: "came true once")
      expect(top_of_the_button).to eq(top)

      select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
      expect(page).to have_css("#alert_preview", text: "This is already the case")
      expect(top_of_the_button).to eq(top)
    end

    it "has room for every line on a small phone, that of the current price included", :aggregate_failures do
      emulate_width(320)
      publish(live_quote("AAPL", price: 95.0, previous_close: 90.0))
      visit new_indicator_alert_path(asset_id: stock.id, indicator_kind: "sma", period: 20)
      expect(page).to have_css(".ts-control", text: "AAPL")
      expect(page).to have_css("#alert_preview", text: "Complete the condition").and have_css("#alert_preview", text: "At the current price")
      top = top_of_the_button

      select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "91"
      expect(page).to have_css("#alert_preview", text: "days out of").and have_css("#alert_preview", text: "This is already the case")
      expect(top_of_the_button).to eq(top)
    end
  end

  it "changes an alert from the list, starting from what it is", :aggregate_failures do
    alert = create(:indicator_alert, user: user, asset: stock, indicator_kind: "macd", period: nil, output: "signal", comparator: "is_above", threshold: 2)
    visit indicator_alerts_path
    click_link "Change"

    expect(page).to have_select("indicator_alert[output]", selected: "Signal")
    select I18n.t("assets.show.macd.title"), from: "indicator_alert[compare_kind]"
    click_button I18n.t("alerts.form.save")

    expect(page).to have_text("Alert changed.")
    expect(alert.reload).to have_attributes(output: "signal", threshold: nil, compare_kind: "macd", compare_output: "macd")
  end

  describe "the check during the session" do
    let(:choice) { "Also check during the session, every five minutes" }

    it "is offered while the indicators can read a day in progress, and shows in the list", :aggregate_failures do
      visit new_indicator_alert_path(asset_id: stock.id)
      expect(page).to have_css(".ts-control", text: "AAPL")
      select I18n.t("assets.show.mfi.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_no_field(choice)
      expect(page).to have_text("needs the whole day")

      select I18n.t("assets.show.cci.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_field(choice).and have_text("only for stocks, ETFs, indices and crypto")

      select I18n.t("assets.show.rsi.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_no_text("needs the whole day")
      expect(page).to have_no_text("only for stocks, ETFs, indices and crypto")
      check choice
      select I18n.t("alerts.comparators.crosses_below"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "30"
      click_button I18n.t("alerts.form.save")

      expect(page).to have_css(".alert-row", text: "Also checked during the session")
      expect(IndicatorAlert.last).to be_during_session
    end

    it "is withdrawn by a comparison with an indicator that needs more", :aggregate_failures do
      visit new_indicator_alert_path(asset_id: stock.id)
      select I18n.t("assets.show.sma.title"), from: "indicator_alert[indicator_kind]"
      select I18n.t("assets.show.vwap.title"), from: "indicator_alert[compare_kind]"
      expect(page).to have_no_field(choice)

      select "A number", from: "Compared with"
      expect(page).to have_field(choice)
    end
  end

  describe "saving a form emptied of its choices" do
    it "asks for each missing one before anything is sent, starting with the first", :aggregate_failures do
      visit new_indicator_alert_path(asset_id: stock.id)
      expect(page).to have_field("Value", with: "30")
      select I18n.t("alerts.form.select_indicator"), from: "Indicator"
      expect(page).to have_field("Value", with: "")
      select I18n.t("alerts.form.select_comparator"), from: "Condition"
      click_button I18n.t("alerts.form.save")

      expect(page.all(".alert-form :is(select, input):invalid").pluck(:id))
        .to eq(%w[indicator_alert_indicator_kind indicator_alert_comparator indicator_alert_threshold])
      expect(page.evaluate_script("document.activeElement.id")).to eq("indicator_alert_indicator_kind")
    end
  end

  describe "saving after failed saves" do
    it "shows only the latest errors each time, then creates the alert", :aggregate_failures do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css(".ts-control", text: "AAPL")
      select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
      fill_in "indicator_alert[period]", with: "50"
      select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "2000000000000"
      click_button I18n.t("alerts.form.save")

      expect(page).to have_css("#indicator_alert_threshold[aria-invalid=true]:focus + .form-error", text: "Value must be a number between")
      expect(page).to have_css(".ts-control", text: "AAPL").and have_no_css(".alert-error")

      other_alert = create(:indicator_alert, user: user)
      fill_in "indicator_alert[threshold]", with: "100.5"
      click_button I18n.t("alerts.form.save")

      expect(page).to have_css(".alert-error", text: "The free plan has one active alert").and have_no_css(".form-error")
      expect(page).to have_css(".ts-control", text: "AAPL")
      expect(page).to have_field("indicator_alert[period]", with: "50")
      expect(page).to have_field("indicator_alert[threshold]", with: "100.5")

      other_alert.destroy!
      click_button I18n.t("alerts.form.save")

      expect(page).to have_current_path(indicator_alerts_path)
      expect(page).to have_text("EMA")
    end
  end

  describe "keeping the visitor's choices" do
    let(:adx) { I18n.t("assets.show.adx.title") }

    def pick_plus_di_crossing_minus_di
      select adx, from: "indicator_alert[indicator_kind]"
      fill_in "indicator_alert[period]", with: "21"
      select I18n.t("alerts.metrics.plus_di"), from: "indicator_alert[output]"
      select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
      select adx, from: "indicator_alert[compare_kind]"
      fill_in "indicator_alert[compare_period]", with: "28"
      select I18n.t("alerts.metrics.minus_di"), from: "indicator_alert[compare_output]"
    end

    it "saves them all", :aggregate_failures do
      visit new_indicator_alert_path(asset_id: stock.id)
      pick_plus_di_crossing_minus_di
      click_button I18n.t("alerts.form.save")

      expect(page).to have_current_path(indicator_alerts_path)
      expect(IndicatorAlert.sole).to have_attributes(
        asset_id: stock.id, indicator_kind: "adx", period: 21, output: "plus_di",
        compare_kind: "adx", compare_period: 28, compare_output: "minus_di", threshold: nil
      )
    end

    context "with the page restored by the Back button" do
      it "keeps every choice", :aggregate_failures do
        visit new_indicator_alert_path(asset_id: stock.id)

        expect(page).to have_css(".ts-control", text: "AAPL")
        pick_plus_di_crossing_minus_di
        click_link I18n.t("common.cancel")
        expect(page).to have_current_path(indicator_alerts_path)

        page.go_back
        expect(page).to have_css(".ts-control", text: "AAPL")
        expect(page).to have_field("indicator_alert[period]", with: "21")
        expect(page).to have_select("indicator_alert[output]", selected: I18n.t("alerts.metrics.plus_di"))
        expect(page).to have_field("indicator_alert[compare_period]", with: "28")
        expect(page).to have_select("indicator_alert[compare_output]", selected: I18n.t("alerts.metrics.minus_di"))
      end
    end

    context "with a failed save" do
      it "shows the indicator to compare with again", :aggregate_failures do
        create(:indicator_alert, user: user)
        visit new_indicator_alert_path(asset_id: stock.id)

        select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
        select adx, from: "indicator_alert[compare_kind]"
        fill_in "indicator_alert[compare_period]", with: "21"
        select I18n.t("alerts.metrics.minus_di"), from: "indicator_alert[compare_output]"
        click_button I18n.t("alerts.form.save")

        expect(page).to have_css(".alert-error")
        expect(page).to have_select("indicator_alert[compare_kind]", selected: adx)
        expect(page).to have_field("indicator_alert[compare_period]", with: "21")
        expect(page).to have_select("indicator_alert[compare_output]", selected: I18n.t("alerts.metrics.minus_di"))
        expect(page).to have_no_field("indicator_alert[threshold]")
      end
    end
  end

  describe "comparing with a number or with an indicator" do
    let(:adx) { I18n.t("assets.show.adx.title") }

    before do
      visit new_indicator_alert_path(asset_id: stock.id)
      select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
      select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
    end

    def pick_adx_minus_di
      select adx, from: "Compared with"
      fill_in "indicator_alert[compare_period]", with: "21"
      select I18n.t("alerts.metrics.minus_di"), from: "indicator_alert[compare_output]"
    end

    it "asks for the number instead of saving the indicator left aside", :aggregate_failures do
      pick_adx_minus_di
      select "A number", from: "Compared with"
      click_button I18n.t("alerts.form.save")
      expect(page).to have_css("#indicator_alert_threshold:invalid:focus")
      expect(IndicatorAlert.count).to eq(0)

      fill_in "Value", with: "25"
      click_button I18n.t("alerts.form.save")
      expect(page).to have_current_path(indicator_alerts_path)
      expect(IndicatorAlert.sole).to have_attributes(threshold: 25, compare_kind: nil, compare_period: nil, compare_output: nil)
    end

    it "keeps the number typed while an indicator takes its place, and saves the one on show", :aggregate_failures do
      fill_in "Value", with: "30"
      pick_adx_minus_di
      expect(page).to have_no_field("Value")
      select "A number", from: "Compared with"
      expect(page).to have_field("Value", with: "30")
      pick_adx_minus_di
      click_button I18n.t("alerts.form.save")

      expect(page).to have_current_path(indicator_alerts_path)
      expect(IndicatorAlert.sole).to have_attributes(threshold: nil, compare_kind: "adx", compare_period: 21, compare_output: "minus_di")
    end

    it "saves the one on show from a page restored by the Back button", :aggregate_failures do
      fill_in "Value", with: "30"
      pick_adx_minus_di
      click_link I18n.t("common.cancel")
      expect(page).to have_current_path(indicator_alerts_path)

      page.go_back
      expect(page).to have_field("indicator_alert[threshold]", disabled: true, visible: :hidden)
      expect(page).to have_select("Compared with", selected: adx)
      click_button I18n.t("alerts.form.save")
      expect(page).to have_current_path(indicator_alerts_path)
      expect(IndicatorAlert.sole).to have_attributes(threshold: nil, compare_kind: "adx", compare_output: "minus_di")
    end
  end

  describe "the indicator picker" do
    it "groups all 48 indicators under their categories, by full name", :aggregate_failures do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css("select[name='indicator_alert[indicator_kind]'] optgroup[label='#{I18n.t('indicator_groups.volume')}']")
      expect(page).to have_css("select[name='indicator_alert[indicator_kind]'] option[value]:not([value=''])", count: 48)
      expect(page).to have_select("indicator_alert[indicator_kind]", with_options: [I18n.t("assets.show.klinger.title")])
    end

    it "lists Price first in the comparison picker only" do
      visit new_indicator_alert_path(asset_id: stock.id)

      compare_options = all("select[name='indicator_alert[compare_kind]'] option[value]:not([value=''])", visible: :all)
      expect(compare_options.first[:value]).to eq("price")
      expect(page).to have_no_css("select[name='indicator_alert[indicator_kind]'] option[value='price']", visible: :all)
    end

    it "creates an alert on an indicator that was not reachable before" do
      visit new_indicator_alert_path(asset_id: stock.id)

      select I18n.t("assets.show.adx.title"), from: "indicator_alert[indicator_kind]"
      fill_in "indicator_alert[period]", with: "14"
      select I18n.t("alerts.metrics.plus_di"), from: "indicator_alert[output]"
      select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "25"

      click_button I18n.t("alerts.form.save")

      expect(page).to have_current_path(indicator_alerts_path)
      expect(page).to have_text("ADX (14) #{I18n.t('alerts.metrics.plus_di')}")
    end

    it "does not offer the lagging Chikou line" do
      visit new_indicator_alert_path(asset_id: stock.id)

      select I18n.t("assets.show.ichimoku.title"), from: "indicator_alert[indicator_kind]"

      expect(page).to have_select("indicator_alert[output]", with_options: [I18n.t("alerts.metrics.tenkan")])
      expect(page).to have_no_select("indicator_alert[output]", with_options: [I18n.t("alerts.metrics.chikou")])
    end
  end

  describe "alert index actions" do
    let!(:alert) { create(:indicator_alert, user: user, asset: stock) }

    before do
      dates = Array.new(30) { |i| Date.new(2026, 12, 21) - 29 + i }
      seed_asset_values(stock, dates) { |_date, i| { close: 100 + i } }
    end

    it "toggles an alert paused, then deletes it", :aggregate_failures do
      visit indicator_alerts_path
      expect(page).to have_text("On Dec 21, 2026: RSI (14) at 100")

      expect(page).to have_no_css(".alert-row .badge")

      within(".alert-row") { click_button I18n.t("alerts.actions.pause") }
      expect(page).to have_css(".alert-row .badge", text: "Paused")
      expect(page).to have_text("On Dec 21, 2026: RSI (14) at 100")

      accept_confirm do
        click_button I18n.t("alerts.actions.delete")
      end
      expect(page).to have_text(I18n.t("alerts.index.empty"))
    end

    context "with two alerts and only a keyboard" do
      let(:user) { create(:user, :pro) }

      before { create(:indicator_alert, user: user, asset: create(:stock, symbol: "MSFT"), active: false) }

      it "keeps the focus after a pause, and on what replaces a deleted alert", :aggregate_failures do
        visit indicator_alerts_path

        within("#indicator_alert_#{alert.id}") { find_button("Pause").send_keys(:enter) }
        expect(page).to have_css("#indicator_alert_#{alert.id} button:focus", text: "Resume")

        accept_confirm { within("#indicator_alert_#{alert.id}") { find_button("Delete").send_keys(:enter) } }
        expect(page).to have_css("p.alert-row:focus", text: "Alert deleted.")
        expect(page).to have_no_text("AAPL")

        accept_confirm { find_button("Delete").send_keys(:enter) }
        expect(page).to have_css("p:focus", text: I18n.t("alerts.index.empty"))
        expect(page).to have_no_text("Prices are daily closes")
        expect(page).to have_no_text("Alert deleted.")
      end

      it "starts at the top of the list again after the Back button", :aggregate_failures do
        visit indicator_alerts_path
        within("#indicator_alert_#{alert.id}") { find_button("Pause").send_keys(:enter) }
        expect(page).to have_css("button:focus", text: "Resume")
        click_link "New indicator alert"
        expect(page).to have_current_path(new_indicator_alert_path)

        page.go_back
        expect(page).to have_button("Resume", count: 2)
        expect(page).to have_no_css("[autofocus]")
        expect(page).to have_no_css("button:focus")
      end
    end
  end

  describe "guest visitor" do
    before do
      Capybara.reset_sessions!
      visit indicator_alerts_path
    end

    it "sees what alerts do, and lands on their own after signing in", :aggregate_failures do
      expect(page).to have_current_path(stock_alerts_path)
      expect(page).to have_css(".stock-alert", text: "RSI falls below 30")

      within(".navbar") { click_link I18n.t("nav.sign_in") }
      fill_in "user[email]", with: user.email
      fill_in "user[password]", with: user.password
      within("main") { click_button I18n.t("nav.sign_in") }

      expect(page).to have_current_path(indicator_alerts_path)
      expect(page).to have_css("h1", text: I18n.t("alerts.index.title"))
    end
  end

  describe "free quota enforcement" do
    before { create(:indicator_alert, user: user, asset: stock) }

    it "blocks a second active alert for a free user" do
      visit new_indicator_alert_path(asset_id: stock.id)

      select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_field("indicator_alert[period]")
      fill_in "indicator_alert[period]", with: "50"
      select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "200"

      click_button I18n.t("alerts.form.save")

      expect(page).to have_css("[role=alert]", text: "The free plan has one active alert, and yours is in use.")
    end
  end
end
