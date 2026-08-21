# frozen_string_literal: true

require "rails_helper"

RSpec.describe "IndicatorAlerts", type: :request do
  let(:user) { create(:user, :pro) }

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
