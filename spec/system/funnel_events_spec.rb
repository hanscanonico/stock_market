# frozen_string_literal: true

require "rails_helper"
require "net/http"

# Stops at Funnel::CaptureService; capture_service_spec covers what goes over the wire.
RSpec.describe "Funnel events", type: :system, js: true do
  fake_posthog = <<~JS
    window.__posthogIdentified = []
    export default {
      init() {},
      capture() {},
      identify(id) { window.__posthogIdentified.push(id) }
    }
  JS

  let(:captured) { Queue.new }
  let(:webhook_secret) { "whsec_#{SecureRandom.hex(16)}" }

  around do |example|
    previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :inline
    importmap = Rails.application.importmap
    real_pin = importmap.packages.fetch("posthog-js").path
    ENV["POSTHOG_KEY"] = "phc_test"
    importmap.pin "posthog-js", to: "data:text/javascript,#{ERB::Util.url_encode(fake_posthog)}"
    example.run
  ensure
    ActiveJob::Base.queue_adapter = previous_adapter
    ENV.delete("POSTHOG_KEY")
    importmap.pin "posthog-js", to: real_pin
  end

  before do
    driven_by(:selenium_chrome_headless)
    allow(Funnel::CaptureService).to receive(:call) { |**event| captured << event }
    allow(Rails.application.credentials).to receive(:stripe).and_return(webhook_secret: webhook_secret)
    allow(Stripe::Checkout::Session).to receive(:create) do |args|
      double(url: args.fetch(:success_url))
    end
  end

  def captured_events
    Array.new(captured.size) { captured.pop }
  end

  # Accepting by click is covered in cookie_consent_spec; the banner slides in, which makes clicks here flaky.
  def accept_cookies
    visit root_path
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
    visit root_path
    wait_for_consent_cookie
  end

  def wait_for_consent_cookie
    page.document.synchronize do
      raise Capybara::ExpectationNotMet, "no consent cookie" unless
        page.evaluate_script("document.cookie").include?("cookie_consent=accepted")
    end
  end

  # The overlay blocks the form until the visitor answers; this stands in for a visitor who has not.
  def hide_consent_banner
    page.execute_script("document.querySelectorAll('.cookie-overlay, .cookie-banner').forEach((el) => el.remove())")
  end

  def fill_in_fields(**values)
    values.each { |id, value| fill_in id.to_s, with: value }
  end

  def sign_up(email, before_submit: nil)
    visit new_user_registration_path
    fill_in_fields(user_email: email, user_password: "password123", user_password_confirmation: "password123")
    before_submit&.call
    click_button I18n.t("devise.registrations.new.sign_up_button")
    expect(page).to have_no_current_path(new_user_registration_path)
  end

  def confirm_and_sign_in(email)
    visit user_confirmation_path(confirmation_token: User.find_by!(email: email).confirmation_token)
    expect(page).to have_current_path(new_user_session_path)
    fill_in_fields(user_email: email, user_password: "password123")
    click_button I18n.t("devise.sessions.new.sign_in_button")
    expect(page).to have_css(".navbar-dropdown-trigger")
  end

  def post_checkout_completed(user)
    event = {
      id: "evt_#{SecureRandom.hex(4)}", type: "checkout.session.completed", created: Time.current.to_i,
      livemode: false,
      data: { object: { client_reference_id: user.id.to_s, customer: "cus_1", subscription: "sub_1",
                        amount_total: 900, currency: "usd" } }
    }.to_json
    timestamp = Time.current
    header = Stripe::Webhook::Signature.generate_header(
      timestamp, Stripe::Webhook::Signature.compute_signature(timestamp, event, webhook_secret)
    )
    uri = URI("http://#{Capybara.server_host}:#{Capybara.server_port}/stripe/webhooks")
    Net::HTTP.post(uri, event, "Content-Type" => "application/json", "Stripe-Signature" => header)
  end

  context "with cookies accepted" do
    it "sends every step of a signup, in order, under one identity", :aggregate_failures do
      asset = create(:stock)
      email = "funnel@example.com"

      accept_cookies
      sign_up(email)
      confirm_and_sign_in(email)
      user = User.find_by!(email: email)

      page.document.synchronize do
        raise Capybara::ExpectationNotMet, "not identified" unless
          page.evaluate_script("window.__posthogIdentified || []").include?(user.id.to_s)
      end

      visit instrument_path(asset.symbol)
      find("form[action='#{watchlist_items_path}'] button", match: :first).click
      page.document.synchronize do
        raise Capybara::ExpectationNotMet, "not on the watchlist" unless user.reload.watchlist_items.exists?
      end

      visit new_subscription_path
      click_button I18n.t("subscriptions.new.subscribe")
      expect(page).to have_current_path(success_subscription_path)
      expect(post_checkout_completed(user).code).to eq("200")

      events = captured_events
      expect(events.pluck(:event)).to eq(
        %w[signed_up email_confirmed activated paywall_viewed checkout_started subscription_started]
      )
      expect(events.pluck(:distinct_id).uniq).to eq([user.id.to_s])
      expect(events.pluck(:timestamp)).to eq(events.pluck(:timestamp).sort)
    end
  end

  context "without cookies accepted" do
    it "sends nothing and leaves no consent on the account", :aggregate_failures do
      email = "silent@example.com"
      sign_up(email, before_submit: -> { hide_consent_banner })

      expect(User.find_by!(email: email).analytics_consented_at).to be_nil
      expect(captured_events).to be_empty
    end
  end

  context "with a visitor who accepted before the consent cookie existed" do
    it "shares the stored consent with the server on their next page" do
      visit root_path
      page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")

      visit root_path

      wait_for_consent_cookie
    end
  end

  context "with a free user hovering an upgrade link" do
    it "counts only the click, once", :aggregate_failures do
      user = create(:user, analytics_consented_at: 1.day.ago)
      login_as(user, scope: :user)
      accept_cookies

      visit cancel_subscription_path
      link = find_link(I18n.t("subscriptions.new.subscribe"))
      link.hover
      # Turbo prefetches after 100ms of hovering; give it the chance to.
      sleep 0.3
      link.click
      expect(page).to have_current_path(new_subscription_path)

      expect(captured_events.pluck(:event)).to eq(["paywall_viewed"])
    end
  end
end
