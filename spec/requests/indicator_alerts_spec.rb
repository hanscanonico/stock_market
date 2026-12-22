# frozen_string_literal: true

require "rails_helper"

RSpec.describe "IndicatorAlerts" do
  let(:user) { create(:user, :pro) }

  describe "GET /indicator_alerts" do
    before { sign_in user }

    context "with one alert more than a page holds" do
      let(:oldest_asset) { create(:stock, symbol: "OLDEST") }

      before do
        row = build(:indicator_alert, user: user, asset: create(:stock)).attributes.except("id", "created_at", "updated_at")
        IndicatorAlert.insert_all(Array.new(Pagy::OPTIONS[:limit]) { row })
        IndicatorAlert.insert_all([row.merge("asset_id" => oldest_asset.id, "created_at" => 1.day.ago)])
      end

      it "links to the second page" do
        get indicator_alerts_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(%(href="#{indicator_alerts_path(page: 2)}"))
        expect(response.body).not_to include("OLDEST")
      end

      it "shows the remaining alert on the second page" do
        get indicator_alerts_path(page: 2)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("OLDEST")
      end

      it "shows the second page in French" do
        get indicator_alerts_path(page: 2), headers: { "Accept-Language" => "fr" }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("OLDEST", I18n.t("alerts.index.title", locale: :fr))
      end

      it "sends a page past the last back to the first" do
        get indicator_alerts_path(page: 3)

        expect(response).to redirect_to(indicator_alerts_path)
      end
    end
  end

  describe "POST /indicator_alerts with an invalid alert" do
    let(:invalid_params) do
      { indicator_alert: { asset_id: create(:stock).id, indicator_kind: "rsi", period: 14, output: "value",
                           threshold: 70, cooldown_hours: 24 } }
    end
    let(:blank_comparator) { "#{IndicatorAlert.human_attribute_name(:comparator)} #{I18n.t('errors.messages.blank')}" }

    before { sign_in user }

    ["text/vnd.turbo-stream.html", "application/json",
     "text/vnd.turbo-stream.html, text/html, application/xhtml+xml"].each do |accept|
      context "with Accept: #{accept}" do
        it "answers the page and its layout as 422 HTML, saving nothing", :aggregate_failures do
          expect { post indicator_alerts_path, params: invalid_params, headers: { "Accept" => accept } }
            .not_to change(IndicatorAlert, :count)

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.media_type).to eq("text/html")
          expect(response.parsed_body.at_css("body.site-body nav")).to be_present
          expect(response.parsed_body.at_css(".alert-error").text).to include(blank_comparator)
        end
      end
    end
  end

  describe "PATCH /indicator_alerts/:id/toggle" do
    before { sign_in user }

    it "pauses an alert whose stored condition no longer validates" do
      alert = create(:indicator_alert, user: user)
      alert.update_columns(indicator_kind: "sma", period: 5)

      patch toggle_indicator_alert_path(alert)

      expect(response).to redirect_to(indicator_alerts_path)
      expect(alert.reload).not_to be_active
    end
  end

  describe "DELETE /indicator_alerts/:id" do
    before { sign_in user }

    it "replaces the list with the empty message once the last alert is gone" do
      alert = create(:indicator_alert, user: user)

      delete indicator_alert_path(alert), as: :turbo_stream

      expect(response.body).to include(I18n.t("alerts.index.empty"))
    end

    it "keeps the list intact while other alerts remain" do
      alert = create(:indicator_alert, user: user)
      create(:indicator_alert, user: user)

      delete indicator_alert_path(alert), as: :turbo_stream

      expect(response.body).not_to include(I18n.t("alerts.index.empty"))
    end
  end
end
