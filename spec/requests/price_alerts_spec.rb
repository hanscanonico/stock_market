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

      expect(page_text).to include("Apple Inc. $341.00 Close Dec 22, 2026")
      expect(enqueued_jobs.map { |job| job["arguments"].first }).to eq([["AAPL"]])
    end

    it "leaves out the price outside the session, which an alert doesn't look at", :aggregate_failures do
      travel_to Time.utc(2026, 12, 23, 23)
      publish(live_quote("AAPL", price: 341.0, at: 2.hours.ago, opens_at: 8.hours.ago, closes_at: 2.hours.ago,
                                 extended: extended_hours(:after, price: 351.0, at: 1.minute.ago)))
      get new_price_alert_path(asset_id: apple.id)

      expect(page_text).to include("$341.00 Close Dec 23, 2026")
      expect(page_text).not_to include("$351.00")
    end

    {
      "" => "Price must be a number", "abc" => "Price must be a number", "-3" => "Price must be above zero",
      "341" => "Choose a price above or below the current one."
    }.each do |typed, message|
      it "says what is wrong with #{typed.inspect}", :aggregate_failures do
        set(typed)

        expect(response).to have_http_status(:unprocessable_content)
        expect(page_text).to include(message)
        expect(PriceAlert.count).to eq(0)
      end
    end

    it "says that an asset is missing", :aggregate_failures do
      set("350", asset: nil)

      expect(response).to have_http_status(:unprocessable_content)
      expect(page_text).to include("Asset must exist")
    end

    it "keeps to the free plan's one alert, of either kind", :aggregate_failures do
      create(:indicator_alert, user: user)
      set("350")

      expect(page_text).to include("free plan allows only 1 active alert(s)")
      expect(PriceAlert.count).to eq(0)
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

    it "leaves an alert that went off as it is", :aggregate_failures do
      alert.update_columns(active: false, reached_on: Date.current, reached_price: 350)
      patch toggle_price_alert_path(alert)

      expect(response).to redirect_to(indicator_alerts_path)
      expect(flash).to be_empty
      expect(alert.reload).not_to be_active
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
      expect(flash[:alert]).to start_with("free plan allows only 1 active alert(s)")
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
        expect(button.css("span").map(&:text)).to eq(["Add Alert", "Alert"])
        expect(button["href"]).to eq(new_price_alert_path(asset_id: apple.id))
      end
    end

    it "leads to the plans once the free alert is used" do
      set("350")
      get instrument_path(symbol: "AAPL")
      expect(button["href"]).to start_with(new_subscription_path)
    end
  end

  it "sends a visitor to sign up, and back to the form they filled in", :aggregate_failures do
    logout(:user)
    get new_price_alert_path(asset_id: apple.id, price: "350", other: "x")

    expect(response).to redirect_to(new_user_registration_path)
    expect(session["user_return_to"]).to eq(new_price_alert_path(asset_id: apple.id, price: "350"))
  end
end
