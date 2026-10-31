# frozen_string_literal: true

require "rails_helper"

RSpec.describe "IndicatorAlerts", type: :request do
  let(:user) { create(:user, :pro) }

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
