# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Subscription upgrade" do
  before { driven_by(:rack_test) }

  describe "pricing page" do
    context "when signed in as free user" do
      let(:user) { create(:user) }

      before { login_as(user, scope: :user) }

      it "renders the pricing page" do
        visit new_subscription_path
        expect(page).to have_text(I18n.t("subscriptions.new.title"))
        expect(page).to have_text(I18n.t("subscriptions.new.free.name"))
        expect(page).to have_text(I18n.t("subscriptions.new.pro.name"))
      end

      it "lists the free plan limits" do
        visit new_subscription_path
        expect(page).to have_text(I18n.t("subscriptions.new.free.features.alerts", count: Entitlement::FREE_ACTIVE_ALERTS))
        expect(page).to have_text(I18n.t("subscriptions.new.free.features.notifications"))
        expect(page).to have_text(I18n.t("subscriptions.new.free.features.screener", count: Entitlement::FREE_DAILY_SCREENER_SCANS))
      end

      it "lists the gated Pro features" do
        visit new_subscription_path
        expect(page).to have_text(I18n.t("subscriptions.new.pro.tagline"))
        expect(page).to have_text(I18n.t("subscriptions.new.pro.features.alerts"))
        expect(page).to have_text(I18n.t("subscriptions.new.pro.features.screener"))
        expect(page).to have_text(I18n.t("subscriptions.new.pro.features.arena", count: Entitlement::PRO_ARENA_AGENTS))
        expect(page).to have_text(I18n.t("subscriptions.new.pro.features.arena_emails"))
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
        expect(page).to have_text(I18n.t("devise.registrations.edit.subscription_active"))
        expect(page).to have_button(I18n.t("devise.registrations.edit.manage_billing"))
      end

      it "does not announce an end date" do
        visit edit_user_registration_path
        sentence_before_date = I18n.t("devise.registrations.edit.subscription_ends", date: "|").split("|").first
        expect(page).to have_no_text(sentence_before_date.strip)
      end
    end

    context "when signed in as a pro user who canceled for the end of the period" do
      let(:user) { create(:user, :with_stripe, subscription_cancel_at: Time.zone.local(2026, 11, 25, 12, 48)) }

      before { login_as(user, scope: :user) }

      it "shows the Pro end date on the account page" do
        visit edit_user_registration_path
        expect(page).to have_text(I18n.t("devise.registrations.edit.subscription_active"))
        expect(page).to have_text(
          I18n.t("devise.registrations.edit.subscription_ends", date: I18n.l(Date.new(2026, 11, 25), format: :long))
        )
      end

      context "with a French browser" do
        before { page.driver.header("Accept-Language", "fr-FR,fr;q=0.9") }

        it "spells the end date in French" do
          visit edit_user_registration_path
          expect(page).to have_text(
            I18n.t("devise.registrations.edit.subscription_ends", date: "25 novembre 2026", locale: :fr)
          )
        end
      end
    end

    context "when signed in as free user on account page" do
      let(:user) { create(:user) }

      before { login_as(user, scope: :user) }

      it "shows free plan info and upgrade link on account page" do
        visit edit_user_registration_path
        expect(page).to have_text(I18n.t("devise.registrations.edit.subscription_free"))
        expect(page).to have_link(I18n.t("gates.upgrade_link"), href: new_subscription_path)
      end
    end
  end
end
