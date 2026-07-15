# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Subscription upgrade", type: :system do
  before { driven_by(:rack_test) }

  describe "pricing page" do
    context "when signed in as free user" do
      let(:user) { create(:user) }

      before { login_as(user, scope: :user) }

      it "renders the pricing page" do
        visit new_subscription_path
        expect(page).to have_content(I18n.t("subscriptions.new.title"))
        expect(page).to have_content(I18n.t("subscriptions.new.free.name"))
        expect(page).to have_content(I18n.t("subscriptions.new.pro.name"))
      end

      it "lists the free plan limits" do
        visit new_subscription_path
        expect(page).to have_content(I18n.t("subscriptions.new.free.features.alerts", count: IndicatorAlert::FREE_ALERT_LIMIT))
        expect(page).to have_content(I18n.t("subscriptions.new.free.features.screener", count: Ability::FREE_SCREENER_DAILY_LIMIT))
      end

      it "lists the gated Pro features" do
        visit new_subscription_path
        expect(page).to have_content(I18n.t("subscriptions.new.pro.tagline"))
        expect(page).to have_content(I18n.t("subscriptions.new.pro.features.alerts"))
        expect(page).to have_content(I18n.t("subscriptions.new.pro.features.screener"))
        expect(page).to have_content(I18n.t("subscriptions.new.pro.features.arena"))
      end

      it "shows the subscribe button" do
        visit new_subscription_path
        expect(page).to have_button(I18n.t("subscriptions.new.subscribe"))
      end

      it "shows upgrade link in navbar" do
        visit root_path
        expect(page).to have_link(I18n.t("nav.upgrade"), href: new_subscription_path, visible: :all)
      end
    end

    context "when signed in as pro user" do
      let(:user) { create(:user, :with_stripe) }

      before { login_as(user, scope: :user) }

      it "shows Pro badge in navbar" do
        visit root_path
        expect(page).to have_css(".badge-warning", text: "Pro", visible: :all)
      end

      it "redirects away from pricing page" do
        visit new_subscription_path
        expect(page).to have_current_path(root_path)
      end

      it "shows billing section on account page" do
        visit edit_user_registration_path
        expect(page).to have_content(I18n.t("devise.registrations.edit.subscription_active"))
        expect(page).to have_button(I18n.t("devise.registrations.edit.manage_billing"))
      end
    end

    context "when signed in as free user on account page" do
      let(:user) { create(:user) }

      before { login_as(user, scope: :user) }

      it "shows free plan info and upgrade link on account page" do
        visit edit_user_registration_path
        expect(page).to have_content(I18n.t("devise.registrations.edit.subscription_free"))
        expect(page).to have_link(I18n.t("gates.upgrade_link"), href: new_subscription_path)
      end
    end
  end
end
