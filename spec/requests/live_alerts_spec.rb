# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A member's alerts at the current price" do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:today) { Date.new(2026, 12, 23) }
  let(:user) { create(:user, :pro) }
  let(:asset) { create(:stock, symbol: "AAPL", currency: "USD") }
  let!(:alert) { create(:indicator_alert, user: user, asset: asset, indicator_kind: "sma", period: 20, threshold: 200) }

  # A Wednesday at noon in New York, after 30 closes at 100.
  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    seed_asset_values(asset, Array.new(30) { |i| today - 30 + i }) { { close: 100 } }
    sign_in user
  end

  def update(url)
    get url, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    return {} if response.body.empty?

    response.parsed_body.css("turbo-stream").to_h { |stream| [stream["target"] || stream["targets"], stream.at_css("template").text.squish] }
  end

  def followed = response.parsed_body.at_css("#live_list")["data-live-quotes-url-value"]

  it "follow the price, with what their indicators become", :aggregate_failures do
    get indicator_alerts_path
    publish(live_quote("AAPL", price: 120.0))

    expect(update(followed).values).to eq(["$120.00 Live", "▲ +20.00%", "At the current price: SMA (20) at 101"])
    expect(response.headers).to include("X-Next-Update" => "30", "X-Robots-Tag" => "noindex")
  end

  it "show that one has gone off since the page was opened", :aggregate_failures do
    buttons = "#actions_indicator_alert_#{alert.id}"
    alert.update_columns(repeat: false, during_session: true, last_triggered_at: 3.days.ago)
    get indicator_alerts_path
    address = followed
    publish(live_quote("AAPL", price: 120.0))
    expect(update(address).keys.join).not_to include(buttons)

    alert.claim_trigger!(Indicators::Answer.new(state: :holds, bar_date: today, value: 201))
    updates = update(address)
    expect(updates["#{buttons}:not([data-gone-off-at='#{Time.current.to_i}'])"]).to match(/\APaused .* triggered .* ago Resume/)
    expect(response.body).to include(%(data-gone-off-at="#{Time.current.to_i}"))
  end

  it "leave the price out of a comparison with it" do
    alert.update!(threshold: nil, compare_kind: "price", compare_output: "value")
    get indicator_alerts_path
    publish(live_quote("AAPL", price: 120.0))

    expect(update(followed).values).to include("At the current price: SMA (20) at 101")
  end

  it "stay in the language of the page", :aggregate_failures do
    get indicator_alerts_path, headers: { "Accept-Language" => "fr" }
    publish(live_quote("AAPL", price: 120.5))

    expect(followed).to start_with("/fr/live-alerts?")
    expect(update(followed).values).to include("Au prix actuel : SMA (20) à 101,025")
  end

  describe "waiting for a price" do
    let!(:price_alert) { create(:price_alert, user: user, asset: asset, price: 130) }

    let(:condition_id) { "price_alert_#{price_alert.id}_condition_asset_#{asset.id}" }

    def distance = response.parsed_body.at_css("##{condition_id}").text.squish

    it "say how far it is from the current price", :aggregate_failures do
      alert.destroy!
      get indicator_alerts_path
      expect(distance).to eq("rises to $130.00 +30.00% to go")

      publish(live_quote("AAPL", price: 125.0))
      expect(update(followed)).to include(condition_id => "rises to $130.00 +4.00% to go")
    end

    it "keep their figures while a new price is on its way", :aggregate_failures do
      get indicator_alerts_path
      expect(update(followed)).to be_empty
      expect(LiveQuotes::Board).to be_expected("AAPL")
    end

    it "say it for a fall, and for a paused one too, in French", :aggregate_failures do
      price_alert.update_columns(direction: "fall", price: 90, active: false)
      get indicator_alerts_path, headers: { "Accept-Language" => "fr" }
      expect(distance).to eq("descend à 90,00 $ encore -10,00 %")
    end

    { "at" => 130.0, "past" => 131.0, "a hair from" => 129.995 }.each do |place, price|
      it "say nothing of a distance once the price is #{place} the one waited for", :aggregate_failures do
        publish(live_quote("AAPL", price: price))
        get indicator_alerts_path
        expect(distance).to eq("rises to $130.00")
        expect(update(followed)).to include(condition_id => "rises to $130.00")
      end
    end

    it "show that the alert has gone off since the page was opened", :aggregate_failures do
      publish(live_quote("AAPL", price: 125.0))
      get indicator_alerts_path
      expect(response.parsed_body.at_css("#price_alert_#{price_alert.id}[data-waiting=true]")).to be_present

      newest = live_quote("AAPL", price: 131.0, at: 1.minute.from_now)
      publish(newest)
      travel(2.minutes)
      price_alert.claim!(LiveQuotes::InstrumentPrice.new(asset: asset, quote: newest))
      updates = update(followed)

      expect(updates).not_to have_key(condition_id)
      new_row = updates["#price_alert_#{price_alert.id}[data-waiting=true]"]
      expect(new_row).to include("rises to $130.00 Rose to $131.00", "Reached", "Wait for another price")
      expect(new_row).not_to include("to go")
      expect(response.body).to include('data-waiting="false"', 'class="alert-sketch"')
    end

    it "leave out the alerts that went off days ago" do
      get indicator_alerts_path
      price_alert.update_columns(active: false, reached_on: today - 2, reached_price: 131, updated_at: 2.days.ago)
      publish(live_quote("AAPL", price: 125.0))
      expect(update(followed).keys.join).not_to include("price_alert")
    end

    it "follow a price changed in another tab" do
      publish(live_quote("AAPL", price: 120.0))
      get indicator_alerts_path
      price_alert.update_columns(price: 90, direction: "fall")
      expect(update(followed)).to include(condition_id => "falls to $90.00 -25.00% to go")
    end

    it "say nothing of a distance on the day of a split" do
      publish(live_quote("AAPL", price: 12.5, previous_close: 10.0))
      get indicator_alerts_path
      expect(distance).to eq("rises to $130.00")
    end

    it "say nothing of a distance for a symbol that is no longer quoted" do
      asset.update_columns(symbol: "GONE", current_price_date: today - 60)
      get indicator_alerts_path
      expect(distance).to eq("rises to $130.00")
    end

    it "count from a price below zero in points only", :aggregate_failures do
      oil = create(:commodity, symbol: "CL=F", current_price: -5, current_price_date: today - 1)
      price_alert.update_columns(asset_id: oil.id, price: 10)
      get indicator_alerts_path
      expect(response.parsed_body.at_css("#price_alert_#{price_alert.id} .alert-condition").text.squish).to eq("rises to $10.00")
    end

    it "count a rate in points" do
      rate = create(:interest_rate, symbol: "^TNX", current_price: 4.1, current_price_date: today - 1)
      price_alert.update_columns(asset_id: rate.id, price: 4.35)
      get indicator_alerts_path
      expect(response.parsed_body.at_css("#price_alert_#{price_alert.id} .alert-condition").text.squish).to eq("rises to 4.35% +0.25 pt to go")
    end
  end

  it "stay between the member and the app", :aggregate_failures do
    publish(live_quote("AAPL", price: 120.0))
    create(:price_alert, user: user, asset: asset, price: 130)
    address = live_alerts_path(symbols: "AAPL", alerts: alert.id)
    sign_in create(:user)
    expect(update(address).values).to eq(["$120.00 Live", "▲ +20.00%"])

    sign_out :user
    expect(update(address)).to be_empty
    expect(response).to have_http_status(:no_content)
  end

  it "stop with the session, which a page left open doesn't extend", :aggregate_failures do
    get indicator_alerts_path
    address = followed
    3.times do
      travel(30.minutes)
      publish(live_quote("AAPL", price: 120.0))
      expect(update(address).values).to include("At the current price: SMA (20) at 101")
    end

    travel(31.minutes)
    expect(update(address)).to be_empty
    expect(response).to have_http_status(:no_content)
    get watchlist_path
    follow_redirect!
    expect(response).to redirect_to(new_user_session_path)
    expect(session["user_return_to"]).to eq("/watchlist")
  end
end
