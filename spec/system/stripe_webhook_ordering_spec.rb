# frozen_string_literal: true

require "rails_helper"
require "net/http"

# Regression cover for F-01: a delayed `invoice.payment_failed` must not hand a
# canceled account its Pro entitlement back. Drives the real HTTP endpoint with
# genuinely signed payloads rather than calling the handler, so the signature
# check, the job, the ledger and the watermark all take part.
RSpec.describe "Stripe webhook ordering", type: :system do
  let(:webhook_secret) { "whsec_#{SecureRandom.hex(16)}" }
  let(:user) { create(:user, :with_stripe) }
  let(:evidence_dir) do
    ENV.fetch("EVIDENCE_DIR", Rails.root.join("tmp/evidence").to_s).tap { |d| FileUtils.mkdir_p(d) }
  end

  # The webhook is posted over real HTTP, so the job has to run before the
  # response comes back for the assertions to see the applied state.
  around do |example|
    previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :inline
    example.run
  ensure
    ActiveJob::Base.queue_adapter = previous_adapter
  end

  before do
    driven_by(:selenium_chrome_headless)
    allow(Rails.application.credentials).to receive(:stripe).and_return(webhook_secret: webhook_secret)
    login_as(user, scope: :user)
  end

  def post_webhook(event)
    payload = event.to_json
    header = Stripe::Webhook::Signature.generate_header(
      Time.current, Stripe::Webhook::Signature.compute_signature(Time.current, payload, webhook_secret)
    )
    uri = URI("http://#{Capybara.server_host}:#{Capybara.server_port}/stripe/webhooks")
    Net::HTTP.post(uri, payload, "Content-Type" => "application/json", "Stripe-Signature" => header)
  end

  def subscription_deleted_event(at:)
    {
      id: "evt_deleted_#{SecureRandom.hex(4)}", type: "customer.subscription.deleted", created: at.to_i,
      data: { object: { id: user.stripe_subscription_id, customer: user.stripe_customer_id, status: "canceled" } }
    }
  end

  def payment_failed_event(subscription_id:, at:)
    {
      id: "evt_failed_#{SecureRandom.hex(4)}", type: "invoice.payment_failed", created: at.to_i,
      data: { object: { id: "in_#{SecureRandom.hex(4)}", customer: user.stripe_customer_id,
                        subscription: subscription_id } }
    }
  end

  # The billing section sits below the fold, and the Pro badge only renders
  # inside the opened account dropdown, so a bare save_screenshot would capture
  # neither. Both have to be brought on screen for the shot to show the plan.
  def screenshot_billing_section(name)
    visit edit_user_registration_path
    click_button I18n.t("cookie_consent.accept") if page.has_button?(I18n.t("cookie_consent.accept"), wait: 1)
    scroll_to(find("h3", text: I18n.t("devise.registrations.edit.subscription"), match: :first), align: :center)
    page.save_screenshot(File.join(evidence_dir, "#{name}-account-billing.png"))
  end

  def screenshot_plan_badge(name)
    visit root_path
    click_button I18n.t("cookie_consent.accept") if page.has_button?(I18n.t("cookie_consent.accept"), wait: 1)
    find(".navbar-dropdown-trigger").click
    expect(page).to have_css(".navbar-dropdown-menu", visible: :visible)
    page.save_screenshot(File.join(evidence_dir, "#{name}-navbar-dropdown.png"))
  end

  it "keeps a canceled account on Free when a stale payment failure arrives late" do
    canceled_subscription_id = user.stripe_subscription_id

    screenshot_billing_section("01-before")
    expect(page).to have_content(I18n.t("devise.registrations.edit.subscription_active"))
    screenshot_plan_badge("02-before")
    expect(page).to have_css(".navbar-dropdown-menu .badge-warning", text: /pro/i)

    # The subscription is canceled at Stripe, and the cancellation arrives first.
    expect(post_webhook(subscription_deleted_event(at: 2.minutes.ago)).code).to eq("200")
    expect(user.reload).to have_attributes(plan: "free", subscription_status: "canceled")

    # The payment failure Stripe generated BEFORE the cancellation now arrives
    # late. It names the subscription the user no longer holds and carries the
    # retained customer id — the exact shape that used to write back `past_due`
    # (a grace status) and restore Pro.
    expect(post_webhook(payment_failed_event(subscription_id: canceled_subscription_id, at: 5.minutes.ago)).code)
      .to eq("200")

    expect(user.reload).to have_attributes(plan: "free", subscription_status: "canceled")

    screenshot_billing_section("03-after-stale-payment-failed")
    expect(page).to have_content(I18n.t("devise.registrations.edit.subscription_free"))
    expect(page).to have_no_content(I18n.t("devise.registrations.edit.subscription_active"))

    screenshot_plan_badge("04-after-stale-payment-failed")
    expect(page).to have_css(".navbar-dropdown-menu", visible: :visible)
    expect(page).to have_no_css(".navbar-dropdown-menu .badge-warning", text: /pro/i)
  end

  it "collapses a redelivery of the same event instead of applying it twice" do
    event = subscription_deleted_event(at: 1.minute.ago)
    visit root_path

    expect(post_webhook(event).code).to eq("200")
    expect(post_webhook(event).code).to eq("200")

    expect(StripeEvent.where(stripe_event_id: event[:id]).count).to eq(1)
    expect(user.reload.plan).to eq("free")
  end
end
