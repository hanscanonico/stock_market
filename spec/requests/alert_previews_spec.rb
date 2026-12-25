# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The preview of an indicator alert" do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:user) { create(:user) }
  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:sma) { { asset_id: apple.id, indicator_kind: "sma", period: 2, output: "value", comparator: "crosses_above", threshold: 100 } }

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    days = NewYorkSession.trading_days(Date.new(2025, 10, 1)..Date.new(2026, 12, 22))
    seed_asset_values(apple, days) { |_date, i| { close: [90, 90, 90, 130].fetch(i % 100, 90) } }
    apple.refresh_price_cache!
    login_as(user, scope: :user)
  end

  def preview(**changes)
    get preview_indicator_alerts_path, params: { indicator_alert: sma.merge(changes).compact }
    text
  end

  def text = response.parsed_body.at_css("#alert_preview")&.text.to_s.squish

  it "says where the indicator stands, and how often the alert goes off", :aggregate_failures do
    expect(preview).to eq("Apple Inc. $90.00 Close Dec 22 0.00% On Dec 22, 2026: SMA (2) at 90 " \
                          "At the closes of the past year, this condition came true 3 times, most recently on Nov 30, 2026.")
    expect(preview(threshold: 109.5)).to end_with("this condition came true 3 times, most recently on Nov 30, 2026.")
    expect(preview(threshold: 110)).to end_with("At the closes of the past year, this condition never came true.")
  end

  it "adds the value at the current price", :aggregate_failures do
    publish(live_quote("AAPL", price: 130.0, previous_close: 90.0))
    expect(preview).to include("At the current price: SMA (2) at 110")

    url = response.parsed_body.at_css("[data-live-quotes-url-value]")["data-live-quotes-url-value"]
    publish(live_quote("AAPL", price: 150.0, previous_close: 90.0, at: 1.minute.from_now))
    get url
    expect(response.body).to include("At the current price: SMA (2) at 120")
  end

  it "says that a level already holds, which a crossing never does", :aggregate_failures do
    expect(preview(comparator: "is_below")).to include("This is already the case: the alert would go off at the next check.")
    expect(preview(comparator: "crosses_below")).to include("came true").and(satisfy { |shown| shown.exclude?("already the case") })
  end

  it "shows what there is of a condition still being filled in", :aggregate_failures do
    expect(preview(comparator: "", threshold: "")).to end_with("On Dec 22, 2026: SMA (2) at 90")
    expect(preview(asset_id: "")).to eq("")
    [{ period: 99_999 }, { indicator_kind: "" }, { indicator_kind: "nothing", comparator: "sideways" }].each do |refused|
      expect(preview(**refused)).to eq("Apple Inc. $90.00 Close Dec 22 0.00%")
    end
  end

  it "is in the form as it opens on an alert already filled in", :aggregate_failures do
    get new_indicator_alert_path(sma)
    expect(text).to include("SMA (2) at 90", "At the closes of the past year")

    get new_indicator_alert_path
    expect(text).to eq("")
  end

  it "stays in a form that is refused" do
    post indicator_alerts_path, params: { indicator_alert: sma.merge(comparator: "") }
    expect(text).to include("SMA (2) at 90")
  end

  it "speaks French" do
    user.update!(locale: "fr")
    expect(preview(comparator: "is_below")).to include("Aux clôtures des douze derniers mois, cette condition s'est réalisée 3 fois, la dernière le", "C'est déjà le cas :")
  end

  it "is for members", :aggregate_failures do
    logout(:user)
    get preview_indicator_alerts_path, params: { indicator_alert: sma }
    expect(response).to redirect_to(new_user_session_path)
    get live_alert_preview_path(sma)
    expect(response).to have_http_status(:no_content)
  end
end
