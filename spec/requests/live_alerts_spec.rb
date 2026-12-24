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

  it "stay between the member and the app", :aggregate_failures do
    publish(live_quote("AAPL", price: 120.0))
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
    expect(response).to redirect_to(new_user_session_path)
    expect(session["user_return_to"]).to eq("/watchlist")
  end
end
