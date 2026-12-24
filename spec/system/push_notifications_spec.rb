# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Notifications on this device", :js do
  let(:user) { create(:user) }
  let(:keys) { attributes_for(:push_subscription) }

  # No test can reach a push service, so the browser gets a subscription of ours. The worker is the real one.
  let(:push_service) do
    <<~JS
      window.device ??= null
      PushManager.prototype.getSubscription = async () => window.device
      PushManager.prototype.subscribe = async (options) => {
        if (window.device) throw new Error("Already subscribed with another key")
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

  def refuse_more_requests
    allow(Rack::Attack.configuration).to receive(:throttled?) do |request|
      request.env["rack.attack.match_data"] = { epoch_time: 0, period: 60 }
      request.post?
    end
  end

  def before_the_page(script) = page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source: script)

  it "are off for an account that another one follows in this browser, until it takes them over", :aggregate_failures do
    theirs = create(:push_subscription)
    permission("granted")
    before_the_page(<<~JS)
      window.device = { endpoint: "#{theirs.endpoint}", unsubscribe: async () => { window.device = null } }
      ServiceWorkerContainer.prototype.getRegistration = async () => ({ pushManager: PushManager.prototype })
    JS
    before_the_page(push_service)
    visit indicator_alerts_path
    device.click_button "Turn on notifications"

    expect(page).to have_text("Notifications are on. The first one is on its way.")
    expect(user.push_subscriptions.sole.endpoint).to eq(keys[:endpoint])
  end

  it "show what our server wrote, and open its page at a click", :aggregate_failures do
    visit indicator_alerts_path
    shown, opened = page.evaluate_async_script(<<~JS)
      const done = arguments[0], handlers = {}, seen = []
      const worker = { addEventListener: (name, handler) => { handlers[name] = handler },
                       registration: { showNotification: async (title, options) => { seen.push({ title, ...options }) } },
                       clients: { openWindow: async (path) => { seen.push(path) } } }
      fetch("/service-worker.js").then((response) => response.text()).then((source) => {
        new Function("self", source)(worker)
        const message = { title: "KO: Rose to $70.00", body: "Dec 24", path: "/instruments/KO" }
        handlers.push({ data: { json: () => message }, waitUntil: () => {} })
        handlers.notificationclick({ notification: { data: seen[0].data, close: () => {} }, waitUntil: () => {} })
        done(seen)
      })
    JS

    expect(shown).to include("title" => "KO: Rose to $70.00", "body" => "Dec 24")
    expect(opened).to eq("/instruments/KO")
  end

  it "say that they couldn't be turned on, by the browser or by us", :aggregate_failures do
    permission("granted")
    visit indicator_alerts_path
    page.execute_script("PushManager.prototype.subscribe = async () => { throw new Error() }")
    expect(device).to have_no_text("couldn't be turned on")
    device.click_button "Turn on notifications"

    expect(device).to have_text("Notifications couldn't be turned on.").and have_button("Turn on notifications", disabled: false)

    refuse_more_requests
    page.execute_script(push_service)
    device.click_button "Turn on notifications"
    expect(device).to have_text("Notifications couldn't be turned on.").and have_button("Turn on notifications", disabled: false)
  end

  it "say how to allow them in a browser that blocks them", :aggregate_failures do
    permission("denied")
    visit indicator_alerts_path

    expect(device).to have_text("Your browser blocks our notifications.").and have_no_button
  end
end
