# frozen_string_literal: true

require "rails_helper"

RSpec.describe "UserLayoutPreferences" do
  let(:user) { create(:user) }

  describe "PATCH /layout_preference/reorder" do
    context "when signed out" do
      it "redirects to sign in and persists nothing" do
        patch layout_preference_reorder_path, params: { positions: %w[stats chart] }

        expect(response).to redirect_to(new_user_session_path)
        expect(UserLayoutPreference.count).to eq(0)
      end
    end

    context "when signed in" do
      before { sign_in user }

      it "persists the submitted order and returns 200" do
        patch layout_preference_reorder_path, params: { positions: %w[stats chart comparison] }

        expect(response).to have_http_status(:ok)
        expect(user.layout_preference.reload.block_order).to eq(%w[stats chart comparison])
      end

      it "filters out unknown keys before saving" do
        patch layout_preference_reorder_path, params: { positions: %w[stats bogus chart] }

        expect(response).to have_http_status(:ok)
        expect(user.layout_preference.reload.block_order).not_to include("bogus")
      end

      it "updates the existing preference rather than creating a second row" do
        user.create_layout_preference!(block_order: %w[chart comparison stats])

        patch layout_preference_reorder_path, params: { positions: %w[stats chart comparison] }

        expect(UserLayoutPreference.where(user: user).count).to eq(1)
        expect(user.layout_preference.reload.block_order).to eq(%w[stats chart comparison])
      end

      context "with a partial order that omits a hidden block" do
        it "keeps the hidden block in its saved position" do
          user.create_layout_preference!(block_order: %w[chart comparison stats])

          # comparison is omitted, as it is when there is no active comparison asset
          patch layout_preference_reorder_path, params: { positions: %w[stats chart] }

          expect(response).to have_http_status(:ok)
          expect(user.layout_preference.reload.block_order).to eq(%w[stats comparison chart])
        end
      end

      context "with an order saved before two of its blocks went" do
        it "replaces it with one of today's blocks", :aggregate_failures do
          user.build_layout_preference(block_order: %w[returns filter chart comparison stats]).save!(validate: false)

          patch layout_preference_reorder_path, params: { positions: %w[stats comparison chart] }

          expect(response).to have_http_status(:ok)
          expect(user.layout_preference.reload.block_order).to eq(%w[stats comparison chart])
        end
      end
    end
  end
end
