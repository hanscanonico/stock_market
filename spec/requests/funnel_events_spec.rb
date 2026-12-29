# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Funnel events" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:consenting_user) { create(:user, analytics_consented_at: 1.day.ago) }

  before { allow(PosthogSettings).to receive(:key).and_return("phc_test") }

  def accept_analytics
    cookies[:cookie_consent] = "accepted"
  end

  def funnel_jobs
    enqueued_jobs.select { |job| job["job_class"] == "FunnelEventJob" }
                 .map { |job| ActiveJob::Arguments.deserialize(job["arguments"]).first.symbolize_keys }
  end

  def funnel_events
    funnel_jobs.pluck(:event)
  end

  describe "signing up" do
    let(:signup_params) do
      { form_stamp: SignupBotTrap.stamp,
        user: { email: "new@example.com", password: "password123" } }
    end

    context "with analytics accepted" do
      before { accept_analytics }

      it "records the consent and reports the signup", :aggregate_failures do
        post user_registration_path, params: signup_params

        user = User.find_by!(email: "new@example.com")
        expect(user.analytics_consented_at).to be_present
        expect(funnel_jobs.sole).to include(event: "signed_up", distinct_id: user.id.to_s)
      end

      it "reports nothing for a rejected signup" do
        post user_registration_path, params: signup_params.deep_merge(user: { password: "abc" })

        expect(funnel_events).to be_empty
      end
    end

    context "without analytics accepted" do
      it "creates the account and reports nothing", :aggregate_failures do
        post user_registration_path, params: signup_params

        expect(User.find_by!(email: "new@example.com").analytics_consented_at).to be_nil
        expect(funnel_events).to be_empty
      end
    end
  end

  describe "confirming an email" do
    let(:user) { create(:user, :unconfirmed, analytics_consented_at: 1.day.ago) }

    it "reports the confirmation, even from a browser that holds no consent cookie" do
      get user_confirmation_path(confirmation_token: user.confirmation_token)

      expect(funnel_events).to eq(["email_confirmed"])
    end

    it "reports nothing for a link that was already used" do
      token = user.confirmation_token
      user.confirm

      get user_confirmation_path(confirmation_token: token)

      expect(funnel_events).to be_empty
    end

    it "reports nothing for a changed address on an account already confirmed" do
      confirmed = consenting_user
      confirmed.update!(email: "changed@example.com")

      get user_confirmation_path(confirmation_token: confirmed.confirmation_token)

      expect(confirmed.reload.email).to eq("changed@example.com")
      expect(funnel_events).to be_empty
    end

    context "with a user who never consented but accepts in the browser they confirm from" do
      let(:user) { create(:user, :unconfirmed) }

      it "records the consent and reports the confirmation", :aggregate_failures do
        accept_analytics

        get user_confirmation_path(confirmation_token: user.confirmation_token)

        expect(user.reload.analytics_consented_at).to be_present
        expect(funnel_events).to eq(["email_confirmed"])
      end
    end
  end

  describe "recording consent for a signed-in user" do
    it "stamps the moment the cookie is first seen, and keeps it" do
      user = create(:user)
      sign_in user
      accept_analytics

      freeze_time do
        get root_path
        first_stamp = user.reload.analytics_consented_at
        expect(first_stamp).to eq(Time.current)

        travel 1.hour
        get root_path
        expect(user.reload.analytics_consented_at).to eq(first_stamp)
      end
    end

    context "with a browser that now refuses" do
      it "clears the stamp, so server-side events stop" do
        user = create(:user, analytics_consented_at: 1.day.ago)
        sign_in user
        cookies[:cookie_consent] = "refused"

        get root_path

        expect(user.reload.analytics_consented_at).to be_nil
      end
    end

    it "leaves a user without the cookie unstamped" do
      user = create(:user)
      sign_in user

      get root_path

      expect(user.reload.analytics_consented_at).to be_nil
    end
  end

  describe "activating" do
    let(:asset) { create(:stock) }
    let(:other_asset) { create(:stock) }
    let(:alert_params) do
      { indicator_alert: { asset_id: asset.id, indicator_kind: "rsi", period: 14, output: "value",
                           comparator: "crosses_above", threshold: "70", repeat: "1", cooldown_hours: 24 } }
    end
    let(:screener_params) do
      { saved_screener: { name: "Oversold", category: "stock", indicator_kind: "rsi", period: 14, output: "value",
                          comparator: "is_below", threshold: "30" } }
    end

    before { sign_in consenting_user }

    it "reports the first watchlist item" do
      post watchlist_items_path, params: { symbol: asset.symbol }

      expect(funnel_jobs.sole).to include(event: "activated", properties: include(via: "watchlist_item"))
    end

    it "reports the first alert" do
      post indicator_alerts_path, params: alert_params

      expect(funnel_jobs.sole).to include(event: "activated", properties: include(via: "indicator_alert"))
    end

    it "reports the first price alert" do
      asset.update!(current_price: 100, current_price_date: Date.current)
      post price_alerts_path, params: { price_alert: { asset_id: asset.id, price: "120" } }

      expect(funnel_jobs.sole).to include(event: "activated", properties: include(via: "price_alert"))
    end

    it "reports the first saved search" do
      post saved_screeners_path, params: screener_params

      expect(funnel_jobs.sole).to include(event: "activated", properties: include(via: "saved_screener"))
    end

    it "reports once, whichever comes next", :aggregate_failures do
      post watchlist_items_path, params: { symbol: asset.symbol }
      post watchlist_items_path, params: { symbol: other_asset.symbol }
      post saved_screeners_path, params: screener_params

      expect(funnel_events).to eq(["activated"])
      expect(consenting_user.reload.activated_at).to be_present
    end

    it "does not report an invalid alert or screen", :aggregate_failures do
      post indicator_alerts_path, params: { indicator_alert: alert_params[:indicator_alert].merge(threshold: "") }
      post saved_screeners_path, params: { saved_screener: screener_params[:saved_screener].merge(name: "") }

      expect(funnel_events).to be_empty
      expect(consenting_user.reload.activated_at).to be_nil
    end

    it "does not report starring an asset already on the watchlist", :aggregate_failures do
      create(:watchlist_item, user: consenting_user, asset: asset)

      post watchlist_items_path, params: { symbol: asset.symbol }

      expect(response).to have_http_status(:redirect)
      expect(funnel_events).to be_empty
    end

    it "does not report a user who activated before tracking began" do
      consenting_user.update!(activated_at: 1.month.ago)

      post watchlist_items_path, params: { symbol: asset.symbol }

      expect(funnel_events).to be_empty
    end
  end

  describe "viewing the paywall" do
    it "reports a free user's view" do
      sign_in consenting_user

      get new_subscription_path

      expect(funnel_events).to eq(["paywall_viewed"])
    end

    it "does not report a Turbo hover prefetch" do
      sign_in consenting_user

      get new_subscription_path, headers: { "X-Sec-Purpose" => "prefetch" }

      expect(funnel_events).to be_empty
    end

    it "does not report a Pro user, who is sent away" do
      sign_in create(:user, :pro, analytics_consented_at: 1.day.ago)

      get new_subscription_path

      expect(funnel_events).to be_empty
    end
  end

  describe "starting checkout" do
    before { sign_in consenting_user }

    it "reports the redirect to Stripe" do
      allow(Stripe::Checkout::Session).to receive(:create).and_return(double(url: "https://checkout.stripe.com/x"))

      post subscription_path

      expect(funnel_jobs.sole).to include(event: "checkout_started", properties: include(billing: "monthly"))
    end

    it "tells the yearly plan from the monthly one" do
      allow(Stripe::Price).to receive(:list).and_return(double(data: [double(id: "price_forty_euros")]))
      allow(Stripe::Checkout::Session).to receive(:create).and_return(double(url: "https://checkout.stripe.com/x"))

      post subscription_path, params: { billing: "yearly" }

      expect(funnel_jobs.sole).to include(event: "checkout_started", properties: include(billing: "yearly"))
    end

    it "does not report a checkout Stripe refused" do
      allow(Stripe::Checkout::Session).to receive(:create).and_raise(Stripe::APIConnectionError.new("down"))

      post subscription_path

      expect(funnel_events).to be_empty
    end

    it "does not report a second checkout blocked by a live subscription" do
      consenting_user.update!(stripe_customer_id: "cus_123")
      allow(Stripe::Subscription).to receive(:list).and_return(double(data: [double(status: "active")]))

      post subscription_path

      expect(funnel_events).to be_empty
    end
  end
end
