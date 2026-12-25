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

  describe "a level, or a crossing, that holds already" do
    let(:already) { "This is already the case: the alert would go off at the next check, if it still is." }

    def preview_state_at(price)
      publish(live_quote("AAPL", price: price, previous_close: 90.0, at: price.seconds.from_now))
      get live_alert_preview_path(sma.merge(comparator: "is_above"))
      response.parsed_body.css("turbo-stream[target=alert_preview_state] template").text.squish
    end

    it "counts the days of a level", :aggregate_failures do
      expect(preview(comparator: "is_above"))
        .to end_with("At the closes of the past year, this was the case on 6 days out of 261, most recently on Dec 1, 2026.")
      expect(preview(comparator: "is_below")).to end_with("on 255 days out of 261, most recently on Dec 22, 2026. #{already}")
      expect(preview(comparator: "is_above", threshold: 500)).to end_with("this was never the case.")
      expect(preview(comparator: "is_above", threshold: 1)).to include("on 261 days out of 261")
    end

    it "reads it at the current price, as the next check may", :aggregate_failures do
      publish(live_quote("AAPL", price: 150.0, previous_close: 90.0))

      expect(preview(comparator: "is_below")).not_to include("already the case")
      expect(preview(comparator: "is_above")).to end_with(already)
      expect(preview(comparator: "crosses_above")).to end_with(already)
    end

    it "leaves out a crossing of the last close, which may have been checked already" do
      travel_to(Time.utc(2026, 12, 1, 17))
      Assets::Value.where(asset_id: apple.id, date: Date.new(2026, 12, 1)..).delete_all
      apple.refresh_price_cache!

      expect(preview).to end_with("most recently on Nov 30, 2026.")
    end

    it "follows the price" do
      expect([85.0, 150.0].map { |price| [price, preview_state_at(price)] }).to eq([[85.0, ""], [150.0, already]])
    end
  end

  it "counts nothing for an asset whose prices are old, which no alert looks at" do
    travel_to(Time.utc(2027, 3, 1, 17))
    expect(preview(comparator: "is_below")).to end_with("On Dec 22, 2026: SMA (2) at 90")
  end

  it "shows what there is of a condition still being filled in", :aggregate_failures do
    expect(preview(comparator: "", threshold: "")).to end_with("On Dec 22, 2026: SMA (2) at 90")
    expect(preview(asset_id: "")).to eq("")
    expect(preview(threshold: "1e400")).to end_with("SMA (2) at 90")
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
    expect(preview(comparator: "is_below")).to include("Aux clôtures des douze derniers mois, cela a été le cas 255 jours sur 261, la dernière fois le", "C'est déjà le cas :")
  end

  it "is for members", :aggregate_failures do
    logout(:user)
    [preview_indicator_alerts_path(indicator_alert: sma), live_alert_preview_path(sma)].each do |address|
      get address
      expect(response).to have_http_status(:no_content)
    end
  end
end
