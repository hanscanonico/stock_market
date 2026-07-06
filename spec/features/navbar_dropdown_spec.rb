# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Navbar Dropdown", type: :feature, js: true do
  let(:user) { create(:user, confirmed_at: Time.current) }

  before { login_as(user, scope: :user) }

  describe "opening the menu" do
    context "after clicking the trigger" do
      it "shows the menu and sets aria-expanded to true", :aggregate_failures do
        visit root_path

        trigger = find(".navbar-dropdown-trigger")
        expect(trigger["aria-expanded"]).to eq("false")

        trigger.click

        expect(page).to have_css(".navbar-dropdown-menu:not([hidden])")
        expect(trigger["aria-expanded"]).to eq("true")
      end
    end
  end

  describe "closing the menu" do
    before do
      visit root_path
      find(".navbar-dropdown-trigger").click
      find(".navbar-dropdown-menu:not([hidden])") # wait for menu to open before running examples
    end

    it "closes via retrigger click, outside click, or Escape", :aggregate_failures do
      find(".navbar-dropdown-trigger").click
      expect(page).to have_css(".navbar-dropdown-menu[hidden]", visible: :hidden)

      find(".navbar-dropdown-trigger").click
      find(".navbar-dropdown-menu:not([hidden])")
      find("body").click
      expect(page).to have_css(".navbar-dropdown-menu[hidden]", visible: :hidden)

      find(".navbar-dropdown-trigger").click
      find(".navbar-dropdown-menu:not([hidden])")
      find("body").send_keys(:escape)
      expect(page).to have_css(".navbar-dropdown-menu[hidden]", visible: :hidden)
    end
  end

  describe "menu content" do
    it "shows the user email, account link, and sign out button", :aggregate_failures do
      visit root_path
      find(".navbar-dropdown-trigger").click

      expect(page).to have_css(".navbar-dropdown-email", text: user.email)
      expect(page).to have_link(I18n.t("nav.account"))
      expect(page).to have_button(I18n.t("nav.sign_out"))
    end
  end
end
