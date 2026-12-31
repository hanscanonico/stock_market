# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::Users" do
  let(:admin) { create(:user, role: "admin") }
  let!(:target) { create(:user, email: "throwaway@example.com") }

  def refreshed_counts
    stats = response.parsed_body.at_css('turbo-stream[action="replace"][target="admin_users_stats"] template')
    stats.css(".stat-value").map { |node| node.text.strip }
  end

  describe "GET /admin/users" do
    before { sign_in admin }

    it "shows each user's current plan and role in their row" do
      target.update!(plan: "pro", role: "admin")

      get admin_users_path

      row = response.parsed_body.at_css("#user_row_#{target.id}")
      expect(row.at_css("select[name='user[plan]'] option[selected]").text).to eq(I18n.t("admin.users.plans.pro"))
      expect(row.at_css("select[name='user[role]'] option[selected]").text).to eq(I18n.t("admin.users.roles.admin"))
      expect(row.css("select[selected]")).to be_empty
    end

    it "shows the day of each user's last visit, and a dash until there is one" do
      target.update!(last_visited_on: Date.new(2026, 12, 30))
      newcomer = create(:user)

      get admin_users_path

      last_visits = [target, newcomer].map do |user|
        response.parsed_body.at_css("#user_row_#{user.id} td:nth-last-child(2)").text
      end
      expect(last_visits).to eq(["30/12/2026", "–"])
    end
  end

  describe "PATCH /admin/users/:id" do
    before { sign_in admin }

    it "answers with a row that shows the new plan" do
      patch admin_user_path(target), params: { user: { plan: "pro" } }, as: :turbo_stream

      row = response.parsed_body.at_css(%(turbo-stream[action="replace"][target="user_row_#{target.id}"] template))
      expect(row.at_css("select[name='user[plan]'] option[selected]").text).to eq(I18n.t("admin.users.plans.pro"))
    end

    it "marks an account as internal and back", :aggregate_failures do
      patch admin_user_path(target), params: { user: { internal: "true" } }, as: :turbo_stream
      expect(target.reload).to be_internal

      patch admin_user_path(target), params: { user: { internal: "false" } }, as: :turbo_stream
      expect(target.reload).not_to be_internal
    end

    it "offers no choice for an admin, who is always internal", :aggregate_failures do
      patch admin_user_path(target), params: { user: { role: "admin" } }, as: :turbo_stream

      row = response.parsed_body.at_css(%(turbo-stream[action="replace"][target="user_row_#{target.id}"] template))
      expect(row.at_css("select[name='user[internal]']")).to be_nil
      expect(row.text).to include(I18n.t("admin.users.analytics.internal"))
    end

    it "refreshes the Total, Pro and Admin counts", :aggregate_failures do
      patch admin_user_path(target), params: { user: { plan: "pro" } }, as: :turbo_stream
      expect(refreshed_counts).to eq(%w[2 1 1])

      patch admin_user_path(target), params: { user: { role: "admin" } }, as: :turbo_stream
      expect(refreshed_counts).to eq(%w[2 1 2])
    end
  end

  describe "DELETE /admin/users/:id" do
    context "with an admin signed in" do
      before { sign_in admin }

      it "deletes the user and removes their row" do
        delete admin_user_path(target), as: :turbo_stream

        expect(User.exists?(target.id)).to be(false)
        expect(response.body).to include(%(action="remove" target="user_row_#{target.id}"))
        expect(response.body).to include(I18n.t("flash.admin.user_deleted", email: "throwaway@example.com"))
      end

      it "deletes the user's screener usage, watchlist, alerts, screeners, preferences and agents" do
        create(:screener_usage, user: target)
        create(:watchlist_item, user: target)
        create(:indicator_alert, user: target)
        create(:saved_screener, user: target)
        create(:user_chart_preference, user: target)
        UserLayoutPreference.create!(user: target, block_order: UserLayoutPreference::DEFAULT_BLOCK_ORDER)
        create(:arena_round, agent: create(:arena_agent, :private_agent, user: target))

        delete admin_user_path(target), as: :turbo_stream

        expect(User.exists?(target.id)).to be(false)
        [ScreenerUsage, WatchlistItem, IndicatorAlert, SavedScreener, UserChartPreference,
         UserLayoutPreference, Arena::Agent].each do |model|
          expect(model.where(user_id: target.id)).to be_empty, "#{model} rows survived"
        end
        expect(Arena::Round.count).to eq(0)
      end

      %w[active trialing past_due].each do |status|
        context "with a #{status} subscription" do
          before { target.update!(stripe_subscription_id: "sub_live", subscription_status: status, plan: "pro") }

          it "keeps the user and their row, and explains why" do
            delete admin_user_path(target), as: :turbo_stream

            expect(User.exists?(target.id)).to be(true)
            expect(response.body).not_to include(%(action="remove"))
            expect(response.body).to include("toast-error")
            expect(response.body).to include(
              I18n.t("flash.admin.user_delete_subscription_active", email: "throwaway@example.com")
            )
          end
        end
      end

      context "with a row the database still ties to the user" do
        before do
          ActiveRecord::Base.connection.execute(<<~SQL.squish)
            CREATE TABLE orphan_refs (user_id bigint NOT NULL REFERENCES users(id));
            INSERT INTO orphan_refs (user_id) VALUES (#{target.id});
          SQL
        end

        it "keeps the user and their row, and shows an error toast" do
          allow(Sentry).to receive(:capture_exception)
          create(:watchlist_item, user: target)

          delete admin_user_path(target), as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(User.exists?(target.id)).to be(true)
          expect(target.watchlist_items.count).to eq(1)
          expect(response.body).not_to include(%(action="remove"))
          expect(response.body).to include("toast-error")
          expect(response.body).to include(I18n.t("flash.admin.user_delete_failed", email: "throwaway@example.com"))
          expect(Sentry).to have_received(:capture_exception)
            .with(instance_of(ActiveRecord::InvalidForeignKey), extra: { user_id: target.id })
        end
      end

      it "leaves the Arena leaderboard and a rival's past rounds rendering" do
        rival = create(:arena_agent, name: "House Rival", slug: "house-rival")
        target.update!(plan: "pro")
        mine = create(:arena_agent, user: target, name: "Deleted Contender")
        create(:arena_round, :settled, agent: mine, started_on: 2.days.ago, ends_on: 2.days.ago, rank: 1)
        create(:arena_round, :settled, agent: rival, started_on: 2.days.ago, ends_on: 2.days.ago, rank: 2)
        create(:arena_round, agent: rival)

        delete admin_user_path(target), as: :turbo_stream
        get alpha_arena_path(horizon: "week")

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("House Rival")
        expect(response.body).not_to include("Deleted Contender")

        get alpha_arena_agent_path("house-rival")

        expect(response).to have_http_status(:ok)
      end

      it "refreshes the Total, Pro and Admin counts" do
        create(:user, :pro)
        create(:user, role: "admin")
        target.update!(plan: "pro")

        delete admin_user_path(target), as: :turbo_stream

        expect(refreshed_counts).to eq(%w[3 1 2])
      end

      it "falls back to a redirect with a flash for a non-Turbo request" do
        delete admin_user_path(target)

        expect(response).to redirect_to(admin_users_path)
        expect(flash[:notice]).to eq(I18n.t("flash.admin.user_deleted", email: "throwaway@example.com"))
        expect(User.exists?(target.id)).to be(false)
      end

      it "refuses to delete the signed-in admin" do
        delete admin_user_path(admin), as: :turbo_stream

        expect(response).to have_http_status(:not_found)
        expect(User.exists?(admin.id)).to be(true)
      end

      context "with a live subscription and a non-Turbo request" do
        before { target.update!(stripe_subscription_id: "sub_live", subscription_status: "active", plan: "pro") }

        it "redirects with the reason as an alert" do
          delete admin_user_path(target)

          expect(response).to redirect_to(admin_users_path)
          expect(flash[:alert]).to eq(
            I18n.t("flash.admin.user_delete_subscription_active", email: "throwaway@example.com")
          )
          expect(User.exists?(target.id)).to be(true)
        end
      end

      context "with a canceled subscription" do
        before { target.update!(stripe_subscription_id: nil, subscription_status: "canceled") }

        it "deletes the user" do
          delete admin_user_path(target), as: :turbo_stream

          expect(User.exists?(target.id)).to be(false)
        end
      end
    end

    context "with a non-admin signed in" do
      before { sign_in create(:user) }

      it "redirects without deleting anyone" do
        delete admin_user_path(target), as: :turbo_stream

        expect(response).to redirect_to(root_path)
        expect(User.exists?(target.id)).to be(true)
      end
    end

    context "with nobody signed in" do
      it "keeps the user" do
        delete admin_user_path(target), as: :turbo_stream

        expect(response).to redirect_to(new_user_session_path)
        expect(User.exists?(target.id)).to be(true)
      end
    end
  end
end
