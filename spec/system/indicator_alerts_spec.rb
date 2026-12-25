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

      # Asset turbo frame loads asynchronously
      expect(page).to have_css("select[name='indicator_alert[asset_id]']")

      select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_field("indicator_alert[period]", with: "20") # its usual one
      fill_in "indicator_alert[period]", with: "9"

      select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "100"

      click_button I18n.t("alerts.form.save")

      expect(page).to have_current_path(indicator_alerts_path)
      expect(page).to have_text("EMA (9)")
    end
  end

  describe "creating a multi-metric alert (MACD)" do
    it "shows the metric picker and creates the alert" do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css("select[name='indicator_alert[asset_id]']")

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
      days = (0...400).map { |ago| Date.new(2026, 12, 22) - ago }.reverse
      seed_asset_values(stock, days) { |_date, i| { close: i == 390 ? 130 : 90 } }
      stock.refresh_price_cache!
    end

    def top_of_the_button = page.evaluate_script("document.querySelector('.alert-form [type=submit]').getBoundingClientRect().top + scrollY")

    it "follows the form as it is filled in", :aggregate_failures do
      visit new_indicator_alert_path(asset_id: stock.id)
      expect(page).to have_css("#alert_preview", text: "Apple Inc.")

      select I18n.t("assets.show.sma.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_css("#alert_preview", text: "On Dec 22, 2026: SMA (20) at 92")

      select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "91"
      expect(page).to have_css("#alert_preview", text: "At the closes of the past year, this condition came true once, on Dec 13, 2026.")

      frame_address = find_by_id("alert_preview")["src"]
      fill_in "indicator_alert[cooldown_hours]", with: "48"
      sleep 0.5
      expect(find_by_id("alert_preview")["src"]).to eq(frame_address)

      choose I18n.t("alerts.form.another_series")
      expect(page).to have_no_css("#alert_preview", text: "came true once")
      expect(page).to have_css("#alert_preview", text: "SMA (20) at 92").and have_css("#alert_preview", text: "Complete the condition")
    end

    it "doesn't move the button as its lines come", :aggregate_failures do
      visit new_indicator_alert_path
      select I18n.t("assets.show.sma.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_css(".ts-control").and have_css("#alert_preview", text: "Choose an asset")
      top = top_of_the_button

      find(".ts-control").click
      find(".ts-dropdown .option", text: "AAPL").click
      expect(page).to have_css("#alert_preview", text: "SMA (20) at 92").and have_css("#alert_preview", text: "Complete the condition")
      expect(top_of_the_button).to eq(top)

      select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "91"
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
    choose I18n.t("alerts.form.another_series")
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
      choose I18n.t("alerts.form.another_series")
      select I18n.t("assets.show.vwap.title"), from: "indicator_alert[compare_kind]"
      expect(page).to have_no_field(choice)

      choose I18n.t("alerts.form.fixed_value")
      expect(page).to have_field(choice)
    end
  end

  describe "saving an empty form" do
    it "asks once for each missing choice, in the order of the form" do
      visit new_indicator_alert_path(asset_id: stock.id)
      expect(page).to have_css(".ts-control", text: "AAPL")
      click_button I18n.t("alerts.form.save")

      expect(page).to have_css(".alert-error li", count: 3)
      expect(page.all(".alert-error li").map(&:text))
        .to eq(["Indicator can't be blank", "Condition can't be blank", "Threshold or comparison indicator can't be blank"])
    end
  end

  describe "saving after failed saves" do
    let(:missing_operand) { I18n.t("activerecord.errors.models.indicator_alert.attributes.base.missing_right_branch") }
    let(:blank_comparator) { "#{I18n.t('activerecord.attributes.indicator_alert.comparator')} #{I18n.t('errors.messages.blank')}" }

    it "shows only the latest errors each time, then creates the alert", :aggregate_failures do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css(".ts-control", text: "AAPL")
      select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
      fill_in "indicator_alert[period]", with: "50"
      select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
      click_button I18n.t("alerts.form.save")

      expect(page).to have_css(".alert-error", text: missing_operand)
      expect(page).to have_css(".ts-control", text: "AAPL")

      select I18n.t("alerts.form.select_comparator"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "100.5"
      click_button I18n.t("alerts.form.save")

      expect(page).to have_css(".alert-error", text: blank_comparator)
      expect(page).to have_no_css(".alert-error", text: missing_operand)
      expect(page).to have_css(".ts-control", text: "AAPL")
      expect(page).to have_field("indicator_alert[period]", with: "50")
      expect(page).to have_field("indicator_alert[threshold]", with: "100.5")

      click_button I18n.t("categories.stock")
      expect(page).to have_css(".category-pill-active", text: I18n.t("categories.stock"))
      choose I18n.t("alerts.form.another_series")
      expect(page).to have_select("indicator_alert[compare_kind]")
      choose I18n.t("alerts.form.fixed_value")
      expect(page).to have_field("indicator_alert[threshold]", with: "100.5")

      select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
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
      choose I18n.t("alerts.form.another_series")
      select adx, from: "indicator_alert[compare_kind]"
      fill_in "indicator_alert[compare_period]", with: "28"
      select I18n.t("alerts.metrics.minus_di"), from: "indicator_alert[compare_output]"
    end

    context "with an asset category clicked after the choices" do
      before { create(:crypto, symbol: "BTC-USD", name: "Bitcoin") }

      it "keeps every choice through the asset list reload and saves them", :aggregate_failures do
        visit new_indicator_alert_path(asset_id: stock.id)

        expect(page).to have_css(".ts-control", text: "AAPL")
        expect(page).to have_css("select[name='indicator_alert[asset_id]'] option", text: "BTC-USD", visible: :all)
        pick_plus_di_crossing_minus_di

        click_button I18n.t("categories.stock")
        expect(page).to have_no_css("select[name='indicator_alert[asset_id]'] option", text: "BTC-USD", visible: :all)
        expect(page).to have_css(".ts-control", text: "AAPL")

        expect(page).to have_field("indicator_alert[period]", with: "21")
        expect(page).to have_select("indicator_alert[output]", selected: I18n.t("alerts.metrics.plus_di"))
        expect(page).to have_field("indicator_alert[compare_period]", with: "28")
        expect(page).to have_select("indicator_alert[compare_output]", selected: I18n.t("alerts.metrics.minus_di"))

        click_button I18n.t("alerts.form.save")
        expect(page).to have_current_path(indicator_alerts_path)

        expect(IndicatorAlert.sole).to have_attributes(
          asset_id: stock.id, indicator_kind: "adx", period: 21, output: "plus_di",
          compare_kind: "adx", compare_period: 28, compare_output: "minus_di", threshold: nil
        )
      end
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

    context "with another series chosen and a failed save" do
      it "shows the chosen series again", :aggregate_failures do
        visit new_indicator_alert_path(asset_id: stock.id)

        expect(page).to have_css(".ts-control", text: "AAPL")
        select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
        fill_in "indicator_alert[period]", with: "50"
        choose I18n.t("alerts.form.another_series")
        select adx, from: "indicator_alert[compare_kind]"
        fill_in "indicator_alert[compare_period]", with: "21"
        select I18n.t("alerts.metrics.minus_di"), from: "indicator_alert[compare_output]"
        click_button I18n.t("alerts.form.save")

        expect(page).to have_css(".alert-error")
        expect(page).to have_checked_field(I18n.t("alerts.form.another_series"))
        expect(page).to have_select("indicator_alert[compare_kind]", selected: adx)
        expect(page).to have_field("indicator_alert[compare_period]", with: "21")
        expect(page).to have_select("indicator_alert[compare_output]", selected: I18n.t("alerts.metrics.minus_di"))
        expect(page).to have_no_field("indicator_alert[threshold]")
      end
    end

    context "with another series chosen but no indicator picked" do
      it "keeps another series chosen after the failed save", :aggregate_failures do
        visit new_indicator_alert_path(asset_id: stock.id)

        expect(page).to have_css(".ts-control", text: "AAPL")
        select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
        select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
        choose I18n.t("alerts.form.another_series")
        click_button I18n.t("alerts.form.save")

        expect(page).to have_css(".alert-error")
        expect(page).to have_checked_field(I18n.t("alerts.form.another_series"))
        expect(page).to have_select("indicator_alert[compare_kind]", selected: I18n.t("alerts.form.select_indicator"))
      end
    end
  end

  describe "submitting only the side on show" do
    let(:adx) { I18n.t("assets.show.adx.title") }
    let(:missing_operand) { I18n.t("activerecord.errors.models.indicator_alert.attributes.base.missing_right_branch") }

    def start_ema_alert
      visit new_indicator_alert_path(asset_id: stock.id)
      expect(page).to have_css(".ts-control", text: "AAPL")
      select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
      fill_in "indicator_alert[period]", with: "50"
    end

    # On a busy machine Chrome can lose a click, so it is made again until the radio is checked.
    def choose_side(side)
      label = I18n.t(side, scope: "alerts.form")
      page.document.synchronize do
        choose label
        raise Capybara::ExpectationNotMet, "#{label} not checked" unless find_field(label).checked?
      end
    end

    def pick_adx_minus_di
      select adx, from: "indicator_alert[compare_kind]"
      fill_in "indicator_alert[compare_period]", with: "21"
      select I18n.t("alerts.metrics.minus_di"), from: "indicator_alert[compare_output]"
    end

    # A second failed save brings back the same error, so the first one must go to tell the answers apart.
    def save_and_expect_missing_operand
      page.execute_script("document.querySelector('.alert-error')?.remove()")
      click_button I18n.t("alerts.form.save")
      expect(page).to have_css(".alert-error", text: missing_operand)
    end

    context "with a fixed value typed, then another series chosen without an indicator" do
      it "never saves the hidden value", :aggregate_failures do
        start_ema_alert
        fill_in "indicator_alert[threshold]", with: "30"
        choose_side :another_series
        save_and_expect_missing_operand
        expect(page).to have_checked_field(I18n.t("alerts.form.another_series"))

        select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
        save_and_expect_missing_operand
        expect(IndicatorAlert.count).to eq(0)

        choose_side :fixed_value
        fill_in "indicator_alert[threshold]", with: "40"
        click_button I18n.t("alerts.form.save")
        expect(page).to have_current_path(indicator_alerts_path)
        expect(IndicatorAlert.sole).to have_attributes(threshold: 40, compare_kind: nil)
      end
    end

    context "with another series picked, then the fixed value chosen and left empty" do
      it "asks for the fixed value instead of saving the hidden series", :aggregate_failures do
        start_ema_alert
        select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
        choose_side :another_series
        pick_adx_minus_di
        choose_side :fixed_value
        save_and_expect_missing_operand
        expect(page).to have_checked_field(I18n.t("alerts.form.fixed_value"))

        save_and_expect_missing_operand
        expect(IndicatorAlert.count).to eq(0)

        fill_in "indicator_alert[threshold]", with: "25"
        click_button I18n.t("alerts.form.save")
        expect(page).to have_current_path(indicator_alerts_path)
        expect(IndicatorAlert.sole).to have_attributes(threshold: 25, compare_kind: nil, compare_period: nil,
                                                       compare_output: nil)
      end
    end

    context "with a fixed value typed and a series picked" do
      it "keeps both while switching and saves the one on show", :aggregate_failures do
        start_ema_alert
        select I18n.t("alerts.comparators.crosses_above"), from: "indicator_alert[comparator]"
        fill_in "indicator_alert[threshold]", with: "30"
        choose_side :another_series
        pick_adx_minus_di
        choose_side :fixed_value
        expect(page).to have_field("indicator_alert[threshold]", with: "30")
        choose_side :another_series
        expect(page).to have_select("indicator_alert[compare_kind]", selected: adx)
        expect(page).to have_select("indicator_alert[compare_output]", selected: I18n.t("alerts.metrics.minus_di"))

        click_button I18n.t("alerts.form.save")
        expect(page).to have_current_path(indicator_alerts_path)
        expect(IndicatorAlert.sole).to have_attributes(threshold: nil, compare_kind: "adx", compare_period: 21,
                                                       compare_output: "minus_di")
      end
    end

    context "with the page restored by the Back button" do
      it "submits the side its radio shows", :aggregate_failures do
        start_ema_alert
        select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
        fill_in "indicator_alert[threshold]", with: "30"
        choose_side :another_series
        pick_adx_minus_di
        click_link I18n.t("common.cancel")
        expect(page).to have_current_path(indicator_alerts_path)

        page.go_back
        expect(page).to have_checked_field(I18n.t("alerts.form.another_series"))
        expect(page).to have_field("indicator_alert[threshold]", disabled: true, visible: :hidden)
        expect(page).to have_select("indicator_alert[compare_kind]", selected: adx, disabled: false)

        click_button I18n.t("alerts.form.save")
        expect(page).to have_current_path(indicator_alerts_path)
        expect(IndicatorAlert.sole).to have_attributes(threshold: nil, compare_kind: "adx", compare_output: "minus_di")
      end
    end
  end

  describe "the indicator picker" do
    it "groups all 48 indicators under their categories, by full name", :aggregate_failures do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css("select[name='indicator_alert[asset_id]']")
      expect(page).to have_css("select[name='indicator_alert[indicator_kind]'] optgroup[label='#{I18n.t('indicator_groups.volume')}']")
      expect(page).to have_css("select[name='indicator_alert[indicator_kind]'] option[value]:not([value=''])", count: 48)
      expect(page).to have_select("indicator_alert[indicator_kind]", with_options: [I18n.t("assets.show.klinger.title")])
    end

    it "lists Price first in the comparison picker only" do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css("select[name='indicator_alert[asset_id]']")
      choose I18n.t("alerts.form.another_series")

      compare_options = all("select[name='indicator_alert[compare_kind]'] option[value]:not([value=''])", visible: :all)
      expect(compare_options.first[:value]).to eq("price")
      expect(page).to have_no_css("select[name='indicator_alert[indicator_kind]'] option[value='price']", visible: :all)
    end

    it "creates an alert on an indicator that was not reachable before" do
      visit new_indicator_alert_path(asset_id: stock.id)

      expect(page).to have_css("select[name='indicator_alert[asset_id]']")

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

      expect(page).to have_css("select[name='indicator_alert[asset_id]']")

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

      # badge-success = active, badge-info = paused
      expect(page).to have_css(".badge-success")

      click_button I18n.t("alerts.actions.pause")
      expect(page).to have_css(".badge-info")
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

        find_button("Pause").send_keys(:enter)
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
        find_button("Pause").send_keys(:enter)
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

      expect(page).to have_css("select[name='indicator_alert[asset_id]']")

      select I18n.t("assets.show.ema.title"), from: "indicator_alert[indicator_kind]"
      expect(page).to have_field("indicator_alert[period]")
      fill_in "indicator_alert[period]", with: "50"
      select I18n.t("alerts.comparators.is_above"), from: "indicator_alert[comparator]"
      fill_in "indicator_alert[threshold]", with: "200"

      click_button I18n.t("alerts.form.save")

      expect(page).to have_text(I18n.t("activerecord.errors.models.indicator_alert.attributes.base.alert_quota_exceeded", limit: Entitlement::FREE_ACTIVE_ALERTS))
    end
  end
end
