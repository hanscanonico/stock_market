# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Notifications on a device" do
  let(:user) { create(:user) }
  let(:keys) { attributes_for(:push_subscription) }

  before { login_as(user, scope: :user) }

  def turn_on(**changes) = post(push_subscription_path, params: { push_subscription: keys.merge(changes) })
  def alerts_page = get(indicator_alerts_path) && response.parsed_body

  # The page always holds the same sentence, hidden, for the script to show.
  def refusal = alerts_page.at_css(".alert-error")&.text

  it "are turned on, with a first one to show it", :aggregate_failures do
    expect { turn_on }.to have_enqueued_job(PushNotificationJob)
      .with(PushSubscription, { title: "Notifications are on", body: "Your alerts will arrive here too.", path: "/indicator_alerts?member=true" })
    expect(user.push_subscriptions.sole).to have_attributes(**keys)

    device = alerts_page.at_css("[data-controller=push-notifications]")
    expect(device["data-push-notifications-endpoints-value"]).to eq([keys[:endpoint]].to_json)
    expect(device["data-push-notifications-key-value"]).to eq(PushKeys.public_key)
    expect(response.body).to include("Notifications are on. The first one is on its way.")
  end

  it "go back to the page they were turned on from", :aggregate_failures do
    post push_subscription_path, params: { push_subscription: keys }, headers: { "Referer" => watchlist_url }
    expect(response).to redirect_to(watchlist_url)

    post push_subscription_path, params: { push_subscription: { endpoint: "https://localhost/" } }, headers: { "Referer" => watchlist_url }
    expect(response).to redirect_to(watchlist_url)

    delete push_subscription_path, params: { endpoint: keys[:endpoint] }, headers: { "Referer" => watchlist_url }
    expect(response).to redirect_to(watchlist_url)
  end

  it "go back to the alerts from any other site" do
    post push_subscription_path, params: { push_subscription: keys }, headers: { "Referer" => "https://example.org/watchlist" }

    expect(response).to redirect_to(indicator_alerts_path)
  end

  it "are offered again on a device turned on with a former key of ours" do
    create(:push_subscription, user: user, server_key: "former")

    expect(alerts_page.at_css("[data-controller=push-notifications]")["data-push-notifications-endpoints-value"]).to eq("[]")
  end

  it "leave no address nor key in the logs" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    shown = filter.filter(push_subscription: keys, endpoint: keys[:endpoint], author: "kept")

    expect(shown).to eq(push_subscription: keys.transform_values { "[FILTERED]" }, endpoint: "[FILTERED]", author: "kept")
  end

  it "are refused to an address that isn't a push service's", :aggregate_failures do
    expect { turn_on(endpoint: "https://localhost/") }.not_to have_enqueued_job
    expect(refusal).to start_with("Notifications couldn't be turned on.")
    expect(PushSubscription.count).to eq(0)
  end

  it "are refused at an address that another account holds", :aggregate_failures do
    theirs = create(:push_subscription, **keys)

    expect { turn_on }.not_to have_enqueued_job
    expect(refusal).to start_with("Notifications couldn't be turned on.")
    expect(PushSubscription.all).to eq([theirs])
  end

  it "are turned off for one device of the user's", :aggregate_failures do
    mine = create_list(:push_subscription, 2, user: user)
    theirs = create(:push_subscription)
    [mine.first, theirs].each { |device| delete push_subscription_path, params: { endpoint: device.endpoint } }

    expect(PushSubscription.all).to contain_exactly(mine.last, theirs)
  end

  it "need an account" do
    logout(:user)

    expect { turn_on }.not_to change(PushSubscription, :count)
  end

  it "are shown by a script at the root of the site, never kept by a cache on the way", :aggregate_failures do
    get "/service-worker.js"

    expect(response.media_type).to eq("text/javascript")
    expect(response.headers["Cache-Control"]).to include("max-age=0", "private")
    expect(response.body).to include("showNotification")
  end
end
