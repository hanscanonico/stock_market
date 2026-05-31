# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Screeners", type: :request do
  let(:free_user) { create(:user) }
  let(:pro_user)  { create(:user, :pro) }

  describe "GET /screeners" do
    context "when not signed in" do
      it "redirects to sign in" do
        get screeners_path
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context "when signed in as a free user" do
      before { sign_in free_user }

      it "returns 200" do
        get screeners_path
        expect(response).to have_http_status(:ok)
      end

      it "shows the gate notice" do
        get screeners_path
        expect(response.body).to include(I18n.t("gates.screener"))
      end

      it "does not show the form" do
        get screeners_path
        expect(response.body).not_to include('name="indicator_kind"')
      end
    end

    context "when signed in as a pro user" do
      before { sign_in pro_user }

      it "returns 200" do
        get screeners_path
        expect(response).to have_http_status(:ok)
      end

      it "shows the screener form" do
        get screeners_path
        expect(response.body).to include('name="indicator_kind"')
      end

      context "with valid screener params" do
        let!(:stock) { create(:stock) }

        before do
          20.times do |i|
            create(:stock_value, asset: stock, date: (25 - i).days.ago, close: 100.0 + (i * 2.0))
          end
        end

        it "returns 200 with results" do
          get screeners_path, params: {
            indicator_kind: "rsi",
            period: 14,
            output: "value",
            comparator: "is_above",
            threshold: "1"
          }
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end
end
