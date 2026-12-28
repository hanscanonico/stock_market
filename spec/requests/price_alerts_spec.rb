# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Price alerts" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:user) { create(:user) }
  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    seed_asset_values(apple, [Date.new(2026, 12, 21), Date.new(2026, 12, 22)]) { |_date, i| { close: 340 + i } }
    apple.refresh_price_cache!
    login_as(user, scope: :user)
  end

  def set(price, asset: apple) = post(price_alerts_path, params: { price_alert: { asset_id: asset&.id, price: price } })
  def page_text = response.parsed_body.at_css("main").text.squish

  describe "setting one" do
    it "answers a refused price in HTML, new or changed, whatever format is asked for", :aggregate_failures do
      post price_alerts_path, params: { price_alert: { asset_id: apple.id, price: "" } }, headers: { "Accept" => "application/json" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.media_type).to eq("text/html")

      alert = create(:price_alert, user: user, asset: apple)
      patch price_alert_path(alert), params: { price_alert: { price: "" } }, headers: { "Accept" => "application/json" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.media_type).to eq("text/html")
    end

    it "waits for a rise from the current price, not from the last close", :aggregate_failures do
      publish(live_quote("AAPL", price: 352.0, previous_close: 341.0))
      set("350")

      expect(user.price_alerts.sole).to have_attributes(direction: "fall", price: 350, active: true)
      expect(response).to redirect_to(indicator_alerts_path)
      expect(flash[:notice]).to eq("Alert on. We'll email you when Apple Inc. falls to $350.00.")
    end

    it "uses the last close while no current price is at hand" do
      set("350")
      expect(user.price_alerts.sole).to be_rise
    end

    it "asks for the price of the asset it is about as the form opens", :aggregate_failures do
      get new_price_alert_path(asset_id: apple.id), headers: { "Sec-Fetch-Dest" => "document" }

      expect(page_text).to include("Apple Inc. $341.00 Close Dec 22")
      expect(enqueued_jobs.map { |job| job["arguments"].first }).to eq([["AAPL"]])
    end

    it "fills in the price of its address, with every decimal and no zero added", :aggregate_failures do
      { "350" => "350", "0.00004567" => "0.00004567" }.each do |given, shown|
        get new_price_alert_path(asset_id: apple.id, price: given)
        expect(response.parsed_body.at_css("#price_alert_price")["value"]).to eq(shown)
      end
    end

    it "suggests levels in the decimals of the price, and confirms the one chosen", :aggregate_failures do
      publish(live_quote("AAPL", price: 0.9996, previous_close: 0.99))
      get new_price_alert_path(asset_id: apple.id)
      link = response.parsed_body.at_css("#price_alert_levels a")
      expect([link.text, link["href"]]).to eq(["+10% $1.0996", new_price_alert_path(asset_id: apple.id, price: 1.0996)])

      set("1.0996")
      expect(flash[:notice]).to eq("Alert on. We'll email you when Apple Inc. rises to $1.0996.")
    end

    it "suggests steps in points for a rate, in French too", :aggregate_failures do
      rate = create(:interest_rate, symbol: "^TNX")
      seed_asset_values(rate, [Date.new(2026, 12, 21), Date.new(2026, 12, 22)]) { { close: 4.1 } }
      rate.refresh_price_cache!
      user.update!(locale: "fr")
      get new_price_alert_path(asset_id: rate.id)

      expect(response.parsed_body.css("#price_alert_levels a").map { |link| link.text.squish })
        .to eq(["+0,50 pt 4,60 %", "+0,25 pt 4,35 %", "-0,25 pt 3,85 %", "-0,50 pt 3,60 %"])
    end

    it "says what the highs and lows are, only once there is one", :aggregate_failures do
      get new_price_alert_path(asset_id: apple.id)
      expect(page_text).to include("Suggested levels")
      expect(page_text).not_to include("Highs and lows")

      seed_asset_values(apple, (1..400).map { |ago| Date.new(2026, 12, 20) - ago }) { { close: 400 } }
      apple.touch
      get new_price_alert_path(asset_id: apple.id)
      expect(page_text).to include("Record close $400.00", "Highs and lows are daily closes, adjusted for splits and dividends.")
    end

    it "refreshes the levels for its form alone", :aggregate_failures do
      publish(live_quote("AAPL", price: 352.0, previous_close: 341.0))
      get live_prices_path(symbols: "AAPL", levels: true)
      levels = response.parsed_body.at_css("turbo-stream[target=price_alert_levels] template")
      expect(levels.at_css("a").text).to eq("+10% $387.20")

      get live_prices_path(symbols: "AAPL")
      expect(response.body).not_to include("price_alert_levels")
    end

    it "leaves out the price outside the session, which an alert doesn't look at", :aggregate_failures do
      travel_to Time.utc(2026, 12, 23, 23)
      publish(live_quote("AAPL", price: 341.0, at: 2.hours.ago, opens_at: 8.hours.ago, closes_at: 2.hours.ago,
                                 extended: extended_hours(:after, price: 351.0, at: 1.minute.ago)))
      get new_price_alert_path(asset_id: apple.id)

      expect(page_text).to include("$341.00 Close Dec 23")
      expect(page_text).not_to include("$351.00")
    end

    {
      "" => "Write the price as a number", "abc" => "Write the price as a number", "-3" => "Choose a price above zero",
      "341" => "Choose a price above or below the current one."
    }.each do |typed, message|
      it "says what is wrong with #{typed.inspect}", :aggregate_failures do
        set(typed)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body.at_css("#price_alert_price_error").text).to start_with(message)
        expect(response.parsed_body.at_css("main [role=alert]")).to be_nil
        expect(PriceAlert.count).to eq(0)
      end
    end

    it "says that an asset is missing", :aggregate_failures do
      set("350", asset: nil)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.at_css("#price_alert_asset_id_error").text).to eq("Choose an asset")
    end

    it "keeps to the free plan's one alert, of either kind", :aggregate_failures do
      create(:indicator_alert, user: user)
      set("350")

      expect(response.parsed_body.at_css("[role=alert]").text.strip).to start_with("The free plan has one active alert")
      expect(PriceAlert.count).to eq(0)
    end
  end

  describe "changing the price" do
    let!(:alert) { create(:price_alert, user: user, asset: apple, price: 350, armed_at: 1.day.ago) }

    def change_to(price) = patch(price_alert_path(alert), params: { price_alert: { price: price } })

    it "opens on the price it waits for, with the asset's own", :aggregate_failures do
      get indicator_alerts_path
      get response.parsed_body.at_css("#price_alert_#{alert.id} a[href$='/edit']")["href"]

      expect(page_text).to include("Change the alert on Apple Inc.", "Apple Inc. $341.00", "Suggested levels")
      expect(page_text).not_to include("yours is in use")
      expect(response.parsed_body.at_css("input[name='price_alert[price]']")["value"]).to eq("350")
      expect(response.parsed_body.at_css("[name='price_alert[asset_id]']")).to be_nil
    end

    it "stays on the same alert as a suggested level is chosen, without JavaScript too", :aggregate_failures do
      get edit_price_alert_path(alert)
      level = response.parsed_body.at_css("#price_alert_levels a")
      expect([level.text, level["href"]]).to eq(["+10% $375.10", edit_price_alert_path(alert, price: 375.1)])

      get level["href"]
      expect(response.parsed_body.at_css("input[name='price_alert[price]']")["value"]).to eq("375.1")
      expect(alert.reload.price).to eq(350)
    end

    it "waits for the new one, with the free alert in use", :aggregate_failures do
      change_to("330")

      expect(response).to redirect_to(indicator_alerts_path)
      expect(flash[:notice]).to eq("Alert on. We'll email you when Apple Inc. falls to $330.00.")
      expect(user.price_alerts.sole).to have_attributes(price: 330, direction: "fall", active: true, armed_at: Time.current)
    end

    it "leaves a paused alert paused, and says so", :aggregate_failures do
      alert.update_columns(active: false)
      change_to("330")

      expect(flash[:notice]).to eq("Saved. The alert is still paused.")
      expect(alert.reload).to have_attributes(price: 330, active: false)
    end

    it "says what is wrong, and keeps the alert as it was", :aggregate_failures do
      change_to("341")

      expect(response).to have_http_status(:unprocessable_content)
      expect(page_text).to include("Change the alert on Apple Inc.", "Choose a price above or below the current one.")
      expect(alert.reload.price).to eq(350)
    end

    it "goes on to a new alert if this one has gone off", :aggregate_failures do
      alert.update_columns(active: false, reached_on: Date.current, reached_price: 350.1)
      change_to("360")
      expect(response).to redirect_to(new_price_alert_path(asset_id: apple.id, price: "360"))
      expect(flash[:notice]).to eq("Rose to $350.10: this alert has gone off. You can set a new one here.")
      expect(alert.reload.price).to eq(350)

      get edit_price_alert_path(alert)
      expect(response).to redirect_to(new_price_alert_path(asset_id: apple.id))
    end

    it "isn't offered on a symbol that is no longer quoted, nor accepted", :aggregate_failures do
      apple.update!(symbol: "GONE", current_price_date: 1.year.ago)
      get indicator_alerts_path
      expect(response.parsed_body.at_css("#price_alert_#{alert.id} a[href$='/edit']")).to be_nil

      [-> { get edit_price_alert_path(alert) }, -> { change_to("350") }, -> { change_to("330") }].each do |request|
        request.call
        expect(response).to redirect_to(instrument_path(apple))
        expect(flash[:alert]).to include("GONE is no longer quoted")
      end
      expect(alert.reload.price).to eq(350)
    end

    { "opened" => ->(alert) { get edit_price_alert_path(alert) },
      "changed" => ->(alert) { patch price_alert_path(alert), params: { price_alert: { price: "330" } } } }.each do |done, request|
      it "refuses that somebody else's is #{done}", :aggregate_failures do
        theirs = create(:price_alert, price: 350)
        instance_exec(theirs, &request)

        expect(response).to have_http_status(:not_found)
        expect(theirs.reload.price).to eq(350)
      end
    end
  end

  describe "pausing and resuming" do
    let!(:alert) { create(:price_alert, user: user, asset: apple, price: 350) }

    it "starts again from the price of that moment", :aggregate_failures do
      patch toggle_price_alert_path(alert)
      expect(alert.reload).not_to be_active

      publish(live_quote("AAPL", price: 360.0, previous_close: 341.0))
      patch toggle_price_alert_path(alert)
      expect(alert.reload).to have_attributes(active: true, direction: "fall", armed_at: Time.current)
    end

    it "turns on again an alert that the end of Pro had paused, which says why until then", :aggregate_failures do
      alert.update_columns(active: false, paused_by_plan: true)
      get indicator_alerts_path
      expect(response.parsed_body.at_css("#price_alert_#{alert.id}").text).to include("The free plan keeps 1 alert on")

      patch toggle_price_alert_path(alert)
      expect(alert.reload).to have_attributes(active: true, paused_by_plan: false)
    end

    it "remembers that the end of Pro paused an alert whose price is changed since" do
      alert.update_columns(active: false, paused_by_plan: true)
      patch price_alert_path(alert), params: { price_alert: { price: 360 } }

      expect(alert.reload).to have_attributes(price: 360, active: false, paused_by_plan: true)
    end

    it "leaves an alert that went off as it is", :aggregate_failures do
      alert.update_columns(active: false, reached_on: Date.current, reached_price: 350)
      patch toggle_price_alert_path(alert)

      expect(response).to redirect_to(indicator_alerts_path)
      expect(flash).to be_empty
      expect(alert.reload).not_to be_active
    end

    it "offers the next alert on the asset, once one has gone off and while the asset is quoted", :aggregate_failures do
      next_alert = "#price_alert_#{alert.id} a[href='#{new_price_alert_path(asset_id: apple.id)}']"
      get indicator_alerts_path
      expect(response.parsed_body.at_css(next_alert)).to be_nil

      alert.update_columns(active: false, reached_on: Date.current, reached_price: 350)
      get indicator_alerts_path
      expect(response.parsed_body.at_css(next_alert).text).to eq("Wait for another price, AAPL, rises to $350.00")

      apple.update!(symbol: "GONE", current_price_date: 1.year.ago)
      get indicator_alerts_path
      expect(response.parsed_body.at_css(next_alert)).to be_nil
    end

    it "tells a member whose free alert is in use, before they fill in either form", :aggregate_failures do
      [new_price_alert_path, new_indicator_alert_path].each do |form|
        get form
        expect(page_text).to include("yours is in use. Pause or delete it in My alerts to save another. Upgrade to Pro")
      end

      alert.update_columns(active: false)
      get new_price_alert_path
      expect(page_text).not_to include("Upgrade to Pro")
    end

    it "says it once on a form that is refused, and still offers Pro and its trial", :aggregate_failures do
      set("360")
      expect(page_text.scan("yours is in use").size).to eq(1)
      gate = response.parsed_body.at_css(".gate-notice")
      expect(gate.at_css("a")["href"]).to eq(new_subscription_path)
      expect(gate.at_css("form").to_h).to include("action" => pro_trial_path)
      expect(gate.at_css("[name=back_to]")).to be_nil
    end

    { "paused" => ->(alert) { patch toggle_price_alert_path(alert) },
      "deleted" => ->(alert) { delete price_alert_path(alert) } }.each do |done, request|
      it "refuses that somebody else's is #{done}", :aggregate_failures do
        theirs = create(:price_alert)
        instance_exec(theirs, &request)

        expect(response).to have_http_status(:not_found)
        expect(theirs.reload).to be_active
      end
    end
  end

  describe "resuming an indicator alert" do
    let(:paused) { create(:indicator_alert, user: user).tap { |alert| alert.update_columns(active: false) } }

    it "keeps to the free plan's one alert, of either kind", :aggregate_failures do
      paused
      set("350")
      patch toggle_indicator_alert_path(paused), as: :turbo_stream

      expect(response).to redirect_to(indicator_alerts_path)
      expect(flash[:alert]).to start_with("The free plan has one active alert, and yours is in use.")
      expect(paused.reload).not_to be_active
    end

    it "works within it" do
      patch toggle_indicator_alert_path(paused), as: :turbo_stream
      expect(paused.reload).to be_active
    end
  end

  it "is one email with one link that stops both kinds", :aggregate_failures do
    price = create(:price_alert, user: user)
    user.update!(plan: "pro")
    indicator = create(:indicator_alert, user: user)
    post unsubscription_path(kind: "indicator_alerts", token: RecurringEmail.new(kind: "indicator_alerts", user: user).token)

    expect([price, indicator].map { |alert| alert.reload.active }).to eq([false, false])
  end

  describe "the button on an instrument's page" do
    def button = response.parsed_body.at_css(".asset-topbar-actions a[href*='alert'], .asset-topbar-actions a[href*='pricing']")

    it "opens the form for that instrument, for a visitor too", :aggregate_failures do
      [-> {}, -> { logout(:user) }].each do |leave|
        leave.call
        get instrument_path(symbol: "AAPL")
        expect(button.css("span").map(&:text)).to eq(["Add alert", "Alert"])
        expect(button["href"]).to eq(new_price_alert_path(asset_id: apple.id))
      end
    end

    context "with the free alert used" do
      before { set("350") }

      it "opens the form, which offers the free trial of Pro" do
        get instrument_path(symbol: "AAPL")
        expect(button["href"]).to eq(new_price_alert_path(asset_id: apple.id))
      end

      it "leads to the plans once that trial is taken" do
        user.update!(pro_trial_ends_at: 1.day.ago)
        get instrument_path(symbol: "AAPL")
        expect(button["href"]).to start_with(new_subscription_path)
      end
    end
  end

  it "asks a member who comes from an email to sign in, and goes on to the form", :aggregate_failures do
    logout(:user)
    path = new_price_alert_path(asset_id: apple.id, member: true)
    get path
    expect(response).to redirect_to(new_user_session_path)

    post user_session_path, params: { user: { email: user.email, password: user.password } }
    expect(response).to redirect_to(path)
  end

  it "sends a visitor to sign up, and back to the form they filled in", :aggregate_failures do
    logout(:user)
    get new_price_alert_path(asset_id: apple.id, price: "350", other: "x")

    expect(response).to redirect_to(new_user_registration_path)
    expect(session["user_return_to"]).to eq(new_price_alert_path(asset_id: apple.id, price: "350"))
  end
end
