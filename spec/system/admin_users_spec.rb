# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin users", :js do
  let(:admin) { create(:user, role: "admin") }

  before do
    login_as(admin, scope: :user)
    accept_cookie_consent
  end

  it "deletes a user after a confirmation naming their email, without reloading the page" do
    create(:user, email: "keeper@example.com")
    doomed = create(:user, email: "doomed@example.com")
    visit admin_users_path
    page.execute_script("window.unreloaded = true")

    within("#admin_users_stats") { expect(page).to have_css(".stat-value", text: "3") }

    message = accept_confirm do
      within("#user_row_#{doomed.id}") { click_button I18n.t("admin.users.index.table.delete") }
    end

    expect(message).to include("doomed@example.com")
    expect(page).to have_css(".toast-success", text: I18n.t("flash.admin.user_deleted", email: "doomed@example.com"))
    expect(page).to have_no_css("#user_row_#{doomed.id}")
    expect(page).to have_css("tr", text: "keeper@example.com")
    within("#admin_users_stats") { expect(page).to have_css(".stat-value", text: "2") }
    expect(page.evaluate_script("window.unreloaded")).to be(true)
  end

  it "says in French which day each user last came" do
    admin.update!(locale: "fr")
    create(:user, email: "regular@example.com", last_visited_on: Date.new(2026, 12, 30))
    visit admin_users_path

    expect(page).to have_css("th", text: "Dernière connexion")
    expect(page).to have_css("tr", text: "regular@example.com").and have_css("td", text: "30/12/2026")
  end

  context "with a Pro user" do
    it "sets them back to Free from the plan dropdown" do
      subscriber = create(:user, :pro, email: "upgraded@example.com")
      visit admin_users_path

      within("#user_row_#{subscriber.id}") do
        expect(page).to have_select("user[plan]", selected: I18n.t("admin.users.plans.pro"))
        select I18n.t("admin.users.plans.free"), from: "user[plan]"
      end

      expect(page).to have_css(".toast-success", text: I18n.t("flash.admin.user_updated", email: "upgraded@example.com"))
      within("#user_row_#{subscriber.id}") do
        expect(page).to have_select("user[plan]", selected: I18n.t("admin.users.plans.free"))
      end
      expect(subscriber.reload.plan).to eq("free")
    end
  end

  context "with one of our own accounts" do
    it "marks it as internal from the PostHog dropdown" do
      ours = create(:user, email: "ours@example.com")
      visit admin_users_path

      within("#user_row_#{ours.id}") do
        select I18n.t("admin.users.analytics.internal"), from: "user[internal]"
      end

      expect(page).to have_css(".toast-success", text: I18n.t("flash.admin.user_updated", email: "ours@example.com"))
      expect(ours.reload).to be_internal
    end
  end

  context "with a user on a live subscription" do
    it "keeps the row and explains why" do
      subscriber = create(:user, :with_stripe, email: "payer@example.com")
      visit admin_users_path

      accept_confirm do
        within("#user_row_#{subscriber.id}") { click_button I18n.t("admin.users.index.table.delete") }
      end

      expect(page).to have_css(
        ".toast-error",
        text: I18n.t("flash.admin.user_delete_subscription_active", email: "payer@example.com")
      )
      expect(page).to have_css("#user_row_#{subscriber.id}")
    end
  end

  context "with the user declining the confirmation" do
    it "keeps the user" do
      survivor = create(:user, email: "survivor@example.com")
      visit admin_users_path

      dismiss_confirm do
        within("#user_row_#{survivor.id}") { click_button I18n.t("admin.users.index.table.delete") }
      end

      expect(page).to have_css("#user_row_#{survivor.id}")
      expect(User.exists?(survivor.id)).to be(true)
    end
  end
end
