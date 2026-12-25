# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Symbols that are no longer quoted" do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:user) { create(:user, :pro) }

  before { travel_to(Time.utc(2026, 12, 24, 18)) }

  def stopped(symbol, name, on:)
    create(:stock, symbol: symbol, name: name, current_price: 15.04, current_price_date: on).tap do |asset|
      create(:stock_value, asset: asset, date: on, close: 15.04)
    end
  end

  def page_of(path, **)
    get(path, **)
    Capybara.string(response.body)
  end

  describe "the instrument page" do
    it "says what a buyer paid, in both languages", :aggregate_failures do
      stopped("AES", "The AES Corporation", on: "2026-12-04")

      expect(page_of("/instruments/AES")).to have_css(
        ".asset-fate", text: "The AES Corporation was bought for $15.00 a share in cash. The deal closed on Dec 2, 2026, " \
                             "and the symbol AES is no longer quoted."
      )
      expect(page_of("/fr/instruments/AES")).to have_css(
        ".asset-fate", text: "The AES Corporation : rachat finalisé le 2 décembre 2026, à 15,00 $ par action en espèces. " \
                             "Le symbole AES n'est plus coté.", normalize_ws: true
      )
    end

    it "gives the day of the last price of the others", :aggregate_failures do
      stopped("AVB", "AvalonBay Communities Inc.", on: "2026-08-24")

      expect(page_of("/instruments/AVB"))
        .to have_css(".asset-fate", text: "The symbol AVB is no longer quoted. Its last price is from Aug 24, 2026.")
      expect(page_of("/fr/instruments/AVB"))
        .to have_css(".asset-fate", text: "Le symbole AVB n'est plus coté. Son dernier prix date du 24 août 2026.")
    end

    it "asks for no week either" do
      stopped("AVB", "AvalonBay Communities Inc.", on: "2026-08-24")

      expect { get "/instruments/AVB/live-quote", params: { period: "week" } }.not_to have_enqueued_job
    end

    it "keeps no room for a chart of the day" do
      stopped("AVB", "AvalonBay Communities Inc.", on: "2026-08-24")

      expect(page_of("/instruments/AVB")).to have_no_css(".day-chart")
    end

    it "offers no alert, and asks for no current price", :aggregate_failures do
      stopped("AVB", "AvalonBay Communities Inc.", on: "2026-08-24")
      page = nil

      expect { page = page_of("/instruments/AVB", headers: { "Sec-Fetch-Dest" => "document" }) }
        .not_to have_enqueued_job(RefreshLiveQuotesJob)
      expect(page).to have_no_link("Add Alert")
      expect(page).to have_no_css("#live_quote")
    end

    it "changes nothing for the others, even with an old price", :aggregate_failures do
      stopped("AAPL", "Apple Inc.", on: "2026-08-24")
      page = page_of("/instruments/AAPL")

      expect(page).to have_link("Add Alert")
      expect(page).to have_css("#live_quote")
      expect(page).to have_no_css(".asset-fate")
    end
  end

  describe "alerts" do
    let(:asset) { stopped("AVB", "AvalonBay Communities Inc.", on: "2026-08-24") }
    let(:refusal) { "The symbol AVB is no longer quoted, so an alert on it could never go off." }

    before { sign_in user }

    it "leaves the symbol out of the choices", :aggregate_failures do
      asset
      stopped("AAPL", "Apple Inc.", on: "2026-12-23")
      get asset_options_indicator_alerts_path

      expect(response.body).to include("AAPL")
      expect(response.body).not_to include("AVB")
    end

    it "refuses a new price alert", :aggregate_failures do
      expect { post price_alerts_path, params: { price_alert: { asset_id: asset.id, price: 20 } } }
        .not_to change(PriceAlert, :count)
      expect(CGI.unescapeHTML(response.body)).to include(refusal)
    end

    it "refuses a new indicator alert" do
      expect(build(:indicator_alert, user: user, asset: asset).tap(&:valid?).errors.full_messages).to eq([refusal])
    end

    context "with an alert set before" do
      let!(:indicator_alert) { build(:indicator_alert, user: user, asset: asset).tap { it.save!(validate: false) } }
      let!(:price_alert) { build(:price_alert, user: user, asset: asset, price: 20).tap { it.save!(validate: false) } }
      let(:row) { "No longer quoted, so this alert can't go off." }

      it "says that it can't go off any more", :aggregate_failures do
        page = page_of(indicator_alerts_path)

        expect(page).to have_css("#indicator_alert_#{indicator_alert.id}", text: row)
        expect(page).to have_css("#price_alert_#{price_alert.id}", text: row)
      end

      it "doesn't say so of one that went off" do
        price_alert.update_columns(active: false, reached_on: "2026-08-20", reached_price: 21)

        expect(page_of(indicator_alerts_path)).to have_no_css("#price_alert_#{price_alert.id}", text: row)
      end

      it "doesn't switch it on again", :aggregate_failures do
        indicator_alert.update_columns(active: false)
        patch toggle_indicator_alert_path(indicator_alert)

        expect(indicator_alert.reload).not_to be_active
        expect(flash[:alert]).to eq(refusal)
      end

      it "leaves the only alert of the free plan for another symbol" do
        user.update!(plan: :free)

        expect(Entitlement.alert_quota_left?(user)).to be(true)
      end

      it "asks for no price on its behalf" do
        allow(RefreshLiveQuotesJob).to receive(:perform_now)
        PriceAlerts::CheckService.call

        expect(RefreshLiveQuotesJob).not_to have_received(:perform_now)
      end
    end

    it "leads from a form filled in with the symbol back to its page", :aggregate_failures do
      [new_price_alert_path(asset_id: asset.id), new_indicator_alert_path(asset_id: asset.id)].each do |form|
        expect(get(form)).to redirect_to("/instruments/AVB")
        expect(flash[:alert]).to eq(refusal)
      end
    end
  end
end
