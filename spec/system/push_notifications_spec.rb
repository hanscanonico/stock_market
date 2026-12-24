# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Notifications on this device", :js do
  let(:user) { create(:user) }
  let(:keys) { attributes_for(:push_subscription) }

  # No test can reach a push service, so the browser gets a subscription of ours. The worker is the real one.
  let(:push_service) do
    <<~JS
      window.device = null
      PushManager.prototype.getSubscription = async () => window.device
      PushManager.prototype.subscribe = async (options) => {
        if (options.applicationServerKey !== "#{PushKeys.public_key}") throw new Error("Unknown key")
        const { endpoint, ...keys } = #{keys.to_json}
        const unsubscribe = async () => { window.device = null }
        return window.device = { endpoint, unsubscribe, toJSON: () => ({ endpoint, keys }) }
      }
    JS
  end

  before do
    login_as(user, scope: :user)
    accept_cookie_consent
  end

  def device = find("[data-controller=push-notifications]")

  def permission(setting)
    page.driver.browser.execute_cdp("Browser.setPermission", permission: { name: "notifications" }, setting: setting)
  end

  it "are turned on, then off", :aggregate_failures do
    permission("granted")
    visit indicator_alerts_path
    page.execute_script(push_service)
    device.click_button "Turn on notifications"

    expect(page).to have_text("Notifications are on. The first one is on its way.")
    expect(device).to have_text("also arrive as notifications on this device").and have_no_button("Turn on notifications")
    expect(user.push_subscriptions.sole).to have_attributes(**keys)

    device.click_button "Turn off"
    expect(page).to have_text("Notifications are off on this device. You still get the emails.")
    expect(device).to have_button("Turn on notifications").and have_no_button("Turn off")
    expect(user.push_subscriptions).to be_empty
  end

  it "say that they couldn't be turned on", :aggregate_failures do
    permission("granted")
    visit indicator_alerts_path
    page.execute_script("PushManager.prototype.subscribe = async () => { throw new Error() }")
    expect(device).to have_no_text("couldn't be turned on")
    device.click_button "Turn on notifications"

    expect(device).to have_text("Notifications couldn't be turned on. Please try again.").and have_button("Turn on notifications", disabled: false)
  end

  it "say how to allow them in a browser that blocks them", :aggregate_failures do
    permission("denied")
    visit indicator_alerts_path

    expect(device).to have_text("Your browser blocks our notifications.").and have_no_button
  end
end
