# frozen_string_literal: true

require "rails_helper"

RSpec.describe "IndicatorAlerts" do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user, :pro) }

  describe "GET /indicator_alerts" do
    before { sign_in user }

    context "with one alert more than a page holds" do
      let(:oldest_asset) { create(:stock, symbol: "OLDEST") }

      before do
        row = build(:indicator_alert, user: user, asset: create(:stock), created_at: Time.current).attributes.except("id", "updated_at")
        oldest_row = row.merge("asset_id" => oldest_asset.id, "created_at" => 1.day.ago)
        IndicatorAlert.insert_all(Array.new(Pagy::OPTIONS[:limit]) { row }.insert(1, oldest_row))
      end

      it "links to the second page" do
        get indicator_alerts_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(%(href="#{indicator_alerts_path(page: 2)}"))
        expect(response.body).not_to include("OLDEST")
      end

      it "shows the remaining alert on the second page" do
        get indicator_alerts_path(page: 2)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("OLDEST")
      end

      it "shows the second page in French" do
        get indicator_alerts_path(page: 2), headers: { "Accept-Language" => "fr" }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("OLDEST", I18n.t("alerts.index.title", locale: :fr))
      end

      it "sends a page past the last back to the first" do
        get indicator_alerts_path(page: 3)

        expect(response).to redirect_to(indicator_alerts_path)
      end
    end
  end

  describe "the current value of each alert" do
    let(:dates) { Array.new(30) { |i| Date.new(2026, 12, 21) - 29 + i } }
    let(:asset) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

    before { sign_in user }

    def seed(asset, step: 1) = seed_asset_values(asset, dates) { |_date, i| { close: 100 + (i * step) } }

    def lines(now: false)
      response.parsed_body.css(".alert-row").map { |row| row.at_css("[id*=values_now]").then { now ? it : it.previous_element }.text.squish }
    end

    it "shows the value for each asset on its last stored day, and links to the asset", :aggregate_failures do
      other = create(:stock)
      [asset, other].each { |each| create(:indicator_alert, user: user, asset: each, indicator_kind: "sma", period: 20, threshold: 200) }
      seed(asset)
      seed(other, step: 0.1234)
      get indicator_alerts_path

      # The average of the last 20 closes, 19.5 steps above 100.
      expect(lines).to contain_exactly("On Dec 21, 2026: SMA (20) at 119.5", "On Dec 21, 2026: SMA (20) at 102.4063")
      expect(response.body).to include(%(href="#{instrument_path(asset)}"))
    end

    it "shows both sides of a comparison, the price first like the condition", :aggregate_failures do
      seed(asset)
      create(:indicator_alert, user: user, asset: asset, indicator_kind: "sma", period: 20, threshold: nil,
                               compare_kind: "price", compare_output: "value")
      get indicator_alerts_path, headers: { "Accept-Language" => "fr" }

      expect(lines).to eq(["Au 21 décembre 2026 : Prix (clôture) à 129, SMA (20) à 119,5"])
    end

    it "says so without enough prices, or without any", :aggregate_failures do
      seed_asset_values(asset, dates.last(5)) { { close: 100 } }
      create(:indicator_alert, user: user, asset: asset, indicator_kind: "sma", period: 20, threshold: 200, created_at: 1.hour.ago)
      create(:indicator_alert, user: user, asset: create(:stock), created_at: 2.hours.ago)
      get indicator_alerts_path

      expect(lines).to eq(["On Dec 21, 2026: SMA (20) has no value yet", "No prices yet"])
    end

    context "with live prices" do
      include_context "with live quotes"

      it "shows the price of the moment in each alert, and says what is checked", :aggregate_failures do
        seed(asset)
        create_list(:indicator_alert, 2, user: user, asset: asset, indicator_kind: "sma", period: 20, threshold: 200)
        publish(live_quote("AAPL", price: 131.58, previous_close: 129.0))
        get indicator_alerts_path, headers: { "Sec-Fetch-Dest" => "document" }

        prices = response.parsed_body.css(".alert-price > span")
        expect(prices.map { |price| price.text.squish }).to eq(["$131.58 Live", "▲ +2.00%"] * 2)
        expect(prices.pluck("id").uniq.size).to eq(4)
        expect(response.body).to include("Checked on daily closes. Those that say so are also checked during the session",
                                         'data-live-quotes-url-value="/live-alerts?alerts=')
        expect(lines).to all(eq("On Dec 21, 2026: SMA (20) at 119.5"))
        # The average of the last 19 closes and of the price.
        expect(lines(now: true)).to all(eq("At the current price: SMA (20) at 120.579"))
      end
    end

    it "draws the past year in each row, and says once how to read it", :aggregate_failures do
      travel_to(Date.new(2026, 12, 22))
      seed(asset)
      create(:indicator_alert, user: user, asset: asset, indicator_kind: "sma", period: 10, threshold: 200)
      get indicator_alerts_path
      expect(response.body.scan(I18n.t("alerts.index.sketches")).size).to eq(1)

      create(:price_alert, user: user, asset: asset, price: 200)
      get indicator_alerts_path
      expect(response.body.scan(I18n.t("alerts.index.sketches")).size).to eq(1)
      drawn = response.parsed_body.css(".alert-row").map { |row| row.css(".alert-sketch line, .alert-sketch polyline, .alert-sketch span").map(&:name) }
      expect(drawn).to eq([%w[line polyline span]] * 2)
    end

    it "reads the prices of every alert at once" do
      travel_to(Date.new(2026, 12, 22))
      seed(asset)
      create(:indicator_alert, user: user, asset: asset)
      get indicator_alerts_path
      one = count_queries { get indicator_alerts_path }
      create_list(:stock, 3).each { |other| seed(other) && create(:indicator_alert, user: user, asset: other) }

      expect(count_queries { get indicator_alerts_path }).to eq(one)
    end
  end

  describe "GET /indicator_alerts as a visitor" do
    def sign_in_through_the_form
      post user_session_path, params: { user: { email: user.email, password: user.password } }
    end

    it "shows what alerts do, in the visitor's language", :aggregate_failures do
      get indicator_alerts_path
      expect(response).to have_http_status(:found).and redirect_to("/stock-alerts")

      get indicator_alerts_path, headers: { "Accept-Language" => "fr" }
      expect(response).to redirect_to("/fr/stock-alerts")
    end

    it "opens the member's own alerts once signed in" do
      get indicator_alerts_path
      follow_redirect!
      sign_in_through_the_form

      expect(response).to redirect_to(indicator_alerts_path)
    end

    it "forgets a link that was only hovered" do
      get indicator_alerts_path, headers: { "X-Sec-Purpose" => "prefetch" }
      get response.location, headers: { "X-Sec-Purpose" => "prefetch" }
      sign_in_through_the_form

      expect(response).to redirect_to(root_path)
    end

    it "leaves an alert that is waiting where it was", :aggregate_failures do
      get new_indicator_alert_path(indicator_kind: "rsi")
      get stock_alerts_path
      sign_in_through_the_form

      expect(response).to redirect_to(new_indicator_alert_path(indicator_kind: "rsi"))
    end
  end

  describe "GET /indicator_alerts/new as a visitor" do
    let(:asset) { create(:stock) }
    let(:condition) { { indicator_kind: "rsi", period: "14", output: "value", comparator: "crosses_below", threshold: "30.0" } }

    it "asks to sign up, then opens the alert it was about to create", :aggregate_failures do
      get new_indicator_alert_path(asset_id: asset.id, **condition, repeat: "0", user_id: "1")
      expect(response).to redirect_to(new_user_registration_path)
      expect(flash[:notice]).to include("It will be waiting for you.")

      post user_session_path, params: { user: { email: user.email, password: user.password } }
      expect(response).to redirect_to(new_indicator_alert_path(asset_id: asset.id, **condition))
    end

    it "opens an empty form after an address too long for the session" do
      get new_indicator_alert_path(**condition, threshold: "9" * 4500)
      expect(flash[:notice]).to eq(I18n.t("gates.alerts_signup"))

      post user_session_path, params: { user: { email: user.email, password: user.password } }
      expect(response).to redirect_to(new_indicator_alert_path)
    end

    it "asks to sign up for an empty form too" do
      get new_indicator_alert_path

      expect(response).to redirect_to(new_user_registration_path)
      expect(flash[:notice]).to eq(I18n.t("gates.alerts_signup"))
    end
  end

  describe "GET /indicator_alerts/new with a condition in the address" do
    let(:condition) { { indicator_kind: "rsi", period: "14", output: "value", comparator: "crosses_below", threshold: "30" } }

    before { sign_in user }

    it "says it in words only if it could be saved", :aggregate_failures do
      get new_indicator_alert_path(condition)
      expect(response.body).to include("Filled in for you: RSI (14) crosses below 30.")

      [{ comparator: "bogus" }, { indicator_kind: "foo" }, { period: "1" }, { threshold: "1e400" }, { threshold: "" }].each do |wrong|
        get new_indicator_alert_path(condition.merge(wrong))
        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("Filled in for you")
      end
    end
  end

  describe "GET /indicator_alerts/new with a period too large to store" do
    it "does not say the alert is filled in" do
      sign_in user
      macd = { indicator_kind: "macd", output: "macd", comparator: "is_above", threshold: "1" }

      get new_indicator_alert_path(macd)
      expect(response.body).to include("Filled in for you")

      get new_indicator_alert_path(macd.merge(period: 2**31))
      expect(response.body).not_to include("Filled in for you")
    end
  end

  describe "POST /indicator_alerts with an invalid alert" do
    let(:invalid_params) do
      { indicator_alert: { asset_id: create(:stock).id, indicator_kind: "rsi", period: 14, output: "value",
                           threshold: 70, cooldown_hours: 24 } }
    end
    let(:blank_comparator) { "#{IndicatorAlert.human_attribute_name(:comparator)} #{I18n.t('errors.messages.blank')}" }

    before { sign_in user }

    ["text/vnd.turbo-stream.html", "application/json",
     "text/vnd.turbo-stream.html, text/html, application/xhtml+xml"].each do |accept|
      context "with Accept: #{accept}" do
        it "answers the page and its layout as 422 HTML, saving nothing", :aggregate_failures do
          expect { post indicator_alerts_path, params: invalid_params, headers: { "Accept" => accept } }
            .not_to change(IndicatorAlert, :count)

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.media_type).to eq("text/html")
          expect(response.parsed_body.at_css("body.site-body nav")).to be_present
          expect(response.parsed_body.at_css("#indicator_alert_comparator_error").text).to eq(blank_comparator)
        end
      end
    end
  end

  describe "POST /indicator_alerts with odd input" do
    let(:asset) { create(:stock) }
    let(:alert_params) do
      { asset_id: asset.id, indicator_kind: "rsi", period: 14, output: "value",
        comparator: "is_above", threshold: "70", cooldown_hours: 24 }
    end
    let(:french) { { "Accept-Language" => "fr" } }

    def post_alert(headers: {}, **changes)
      post indicator_alerts_path, params: { indicator_alert: alert_params.merge(changes) }, headers: headers
    end

    def error_messages
      response.parsed_body.css("[role=alert] p, .form-error").map { it.text.strip }
    end

    def threshold_field_value
      response.parsed_body.at_css("input[name='indicator_alert[threshold]']")["value"]
    end

    before { sign_in user }

    context "with a period too large to store on indicators that take none" do
      let(:too_large) { 2**31 }

      it "names the period, on both sides of the condition", :aggregate_failures do
        post_alert(indicator_kind: "macd", output: "macd", period: too_large)
        expect(error_messages).to eq(["Period is invalid"])

        post_alert(threshold: "", compare_kind: "price", compare_period: -too_large - 1)
        expect(error_messages).to eq(["Comparison period is invalid"])
      end

      it "saves the largest one that fits" do
        post_alert(indicator_kind: "macd", output: "macd", period: too_large - 1)

        expect(IndicatorAlert.last.period).to eq(too_large - 1)
      end
    end

    context "with a period too large to store on an indicator that takes one" do
      it "only says what the indicator accepts", :aggregate_failures do
        post_alert(period: 2**31)

        expect(error_messages.size).to eq(1)
        expect(error_messages.first).to start_with("Period must be a whole number between")
      end
    end

    context "with a checkbox sent blank" do
      it "names it in English and in French, saving nothing", :aggregate_failures do
        expect { post_alert(repeat: "") }.not_to change(IndicatorAlert, :count)
        expect(error_messages).to eq(["Repeat is not included in the list"])

        expect { post_alert(during_session: "", headers: french) }.not_to change(IndicatorAlert, :count)
        expect(error_messages).to eq(["Vérifier pendant la séance ne fait pas partie des choix proposés"])

        post_alert(repeat: "", headers: french)
        expect(error_messages).to eq(["Répéter ne fait pas partie des choix proposés"])
      end
    end

    context "without an asset" do
      it "says so in English and in French", :aggregate_failures do
        post_alert(asset_id: "")
        expect(error_messages).to eq(["Choose an asset"])

        post_alert(asset_id: "", headers: french)
        expect(error_messages).to eq(["Choisissez un actif"])
      end
    end

    context "with a comparator the form does not offer" do
      it "answers the form with one error for it in English, saving nothing", :aggregate_failures do
        expect { post_alert(comparator: "bogus") }.not_to change(IndicatorAlert, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(error_messages).to eq(["Condition is not one of the choices on offer"])
      end

      it "names it in French" do
        post_alert(comparator: "bogus", headers: french)

        expect(error_messages).to eq(["Condition ne fait pas partie des choix proposés"])
      end
    end

    context "with a blank comparator" do
      it "reads the blank error once, in English and in French", :aggregate_failures do
        post_alert(comparator: "")
        expect(error_messages).to eq(["Condition can't be blank"])

        post_alert(comparator: "", headers: french)
        expect(error_messages).to eq(["Condition doit être remplie"])
      end
    end

    ["abc", "12abc", "1,5", "NaN", "Infinity", "0x1A"].each do |typed|
      context "with the threshold #{typed.inspect}" do
        it "answers the form with one threshold error, saving nothing", :aggregate_failures do
          expect { post_alert(threshold: typed) }.not_to change(IndicatorAlert, :count)

          expect(response).to have_http_status(:unprocessable_content)
          expect(error_messages).to eq(["Value must be a number, written with a point for decimals (for example 1.5)"])
          expect(threshold_field_value).to be_nil
        end

        it "names the error in French" do
          post_alert(threshold: typed, headers: french)

          expect(error_messages).to eq(["Valeur doit être un nombre, avec un point pour les décimales (par exemple 1.5)"])
        end
      end
    end

    { "1e3" => 1000, " 5 " => 5, "+5" => 5, "1_000" => 1000, "-3.5" => -3.5 }.each do |typed, stored|
      context "with the threshold #{typed.inspect}" do
        it "saves #{stored}" do
          post_alert(threshold: typed)

          expect(IndicatorAlert.last.threshold).to eq(stored)
        end
      end
    end

    context "with a blank threshold and a compared series" do
      it "saves the alert" do
        expect { post_alert(threshold: "", compare_kind: "sma", compare_period: 50, compare_output: "value") }
          .to change(IndicatorAlert, :count).by(1)
      end
    end

    context "with a threshold past the column" do
      it "keeps the range error and the number in the field", :aggregate_failures do
        post_alert(threshold: "2000000000000")

        expect(error_messages).to eq(["Value must be a number between -999,999,999,999 and 999,999,999,999"])
        expect(BigDecimal(threshold_field_value)).to eq(2_000_000_000_000)
      end
    end
  end

  describe "changing an alert" do
    let(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.", current_price: 340, current_price_date: Date.current) }
    let!(:alert) { create(:indicator_alert, user: user, asset: apple, indicator_kind: "rsi", period: 21, threshold: 30, comparator: "crosses_below") }
    let(:form) { { indicator_kind: "sma", period: 50, output: "value", comparator: "is_above", compare_kind: "price", compare_output: "value" } }

    before { login_as(user, scope: :user) }

    def main = response.parsed_body.at_css("main")

    it "opens the form as the alert is, without the choice of an asset", :aggregate_failures do
      get indicator_alerts_path
      get response.parsed_body.at_css("#indicator_alert_#{alert.id} a[href$='/edit']")["href"]

      expect(main.at_css("h1").text).to eq("Change the alert on Apple Inc.")
      expect(main.text).not_to include("yours is in use")
      expect(main.at_css("form.alert-form")["data-indicator-alert-saved-period-value"]).to eq("21")
      expect(main.at_css("[name='indicator_alert[threshold]']")["value"]).to eq("30")
      expect(main.css("[name='indicator_alert[asset_id]']").map { |field| [field["type"], field["value"]] }).to eq([["hidden", apple.id.to_s]])
    end

    it "takes the new condition, on the same asset, with the free alert in use", :aggregate_failures do
      user.free!
      patch indicator_alert_path(alert), params: { indicator_alert: form.merge(asset_id: create(:stock).id) }

      expect(response).to redirect_to(indicator_alerts_path)
      expect(flash[:notice]).to eq("Alert changed.")
      expect(user.indicator_alerts.sole).to have_attributes(asset: apple, indicator_kind: "sma", threshold: nil, compare_kind: "price", active: true)
    end

    it "leaves a paused alert paused, and says so", :aggregate_failures do
      alert.update_columns(active: false)
      patch indicator_alert_path(alert), params: { indicator_alert: form }

      expect(flash[:notice]).to eq(%(Saved. The alert is paused: "Resume" turns it back on.))
      expect(alert.reload).to have_attributes(indicator_kind: "sma", active: false)
    end

    it "sends a form that is refused back as it was filled in", :aggregate_failures do
      patch indicator_alert_path(alert), params: { indicator_alert: form.merge(comparator: "") }

      expect(response).to have_http_status(:unprocessable_content)
      expect(main.at_css("h1").text).to eq("Change the alert on Apple Inc.")
      expect(main.at_css("#indicator_alert_comparator + .form-error").text).to eq("Condition can't be blank")
      expect(main.at_css("[name='indicator_alert[compare_kind]'] [selected]")["value"]).to eq("price")
      expect(alert.reload.indicator_kind).to eq("rsi")
    end

    it "leads to the page of a symbol that is no longer quoted", :aggregate_failures do
      apple.update!(symbol: "GONE", current_price_date: 1.year.ago)
      get indicator_alerts_path
      expect(response.parsed_body.at_css("#indicator_alert_#{alert.id} a[href$='/edit']")).to be_nil

      [-> { get edit_indicator_alert_path(alert) }, -> { patch indicator_alert_path(alert), params: { indicator_alert: form } }].each do |request|
        request.call
        expect(response).to redirect_to(instrument_path(apple))
      end
      expect(alert.reload.indicator_kind).to eq("rsi")
    end

    { "opened" => ->(theirs) { get edit_indicator_alert_path(theirs) },
      "changed" => ->(theirs) { patch indicator_alert_path(theirs), params: { indicator_alert: form } } }.each do |done, request|
      it "refuses that somebody else's is #{done}", :aggregate_failures do
        theirs = create(:indicator_alert)
        instance_exec(theirs, &request)

        expect(response).to have_http_status(:not_found)
        expect(theirs.reload.indicator_kind).to eq("rsi")
      end
    end
  end

  describe "PATCH /indicator_alerts/:id/toggle" do
    before { sign_in user }

    it "pauses an alert whose stored condition no longer validates" do
      alert = create(:indicator_alert, user: user)
      alert.update_columns(indicator_kind: "sma", period: 1)

      patch toggle_indicator_alert_path(alert)

      expect(response).to redirect_to(indicator_alerts_path)
      expect(alert.reload).not_to be_active
    end

    it "turns on again an alert that the end of Pro had paused, which says why until then", :aggregate_failures do
      user.update!(plan: :free)
      alert = create(:indicator_alert, user: user, active: false, paused_by_plan: true)
      get indicator_alerts_path
      expect(response.parsed_body.at_css("#indicator_alert_#{alert.id}").text).to include("The free plan keeps 1 alert on")

      patch toggle_indicator_alert_path(alert), as: :turbo_stream
      expect(response.body).not_to include("The free plan keeps")
      expect(alert.reload).to have_attributes(active: true, paused_by_plan: false)
    end

    it "blames no plan for an alert that couldn't start again once Pro was back" do
      create(:indicator_alert, user: user, active: false, paused_by_plan: true)
      get indicator_alerts_path

      expect(response.body).not_to include("The free plan keeps")
    end

    it "answers with the badge and the buttons only, so the price beside them keeps following", :aggregate_failures do
      alert = create(:indicator_alert, user: user)
      patch toggle_indicator_alert_path(alert), as: :turbo_stream

      expect(response.parsed_body.css("turbo-stream").pluck("target")).to eq(["actions_indicator_alert_#{alert.id}"])
      expect(response.body).to include("Paused")
    end
  end

  describe "DELETE /indicator_alerts/:id" do
    before { sign_in user }

    it "replaces the list with four examples once the last alert is gone", :aggregate_failures do
      alert = create(:indicator_alert, user: user)

      delete indicator_alert_path(alert), as: :turbo_stream

      examples = Nokogiri::HTML5.fragment(response.parsed_body.at_css("[target=indicator_alerts] template").inner_html)
      expect(examples.css(".stock-alert").size).to eq(4)
      expect(examples.at_css("p[autofocus]").text).to include(I18n.t("alerts.index.empty"))
    end

    it "keeps the list intact while other alerts remain" do
      alert = create(:indicator_alert, user: user)
      create(:indicator_alert, user: user)

      delete indicator_alert_path(alert), as: :turbo_stream

      expect(response.body).not_to include(I18n.t("alerts.index.empty"))
    end
  end
end
