# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Navbar Dropdown", type: :feature, js: true do
  let(:user) { create(:user, confirmed_at: Time.current) }

  before { login_as(user, scope: :user) }

  describe "opening the menu" do
    context "after clicking the trigger" do
      it "shows the dropdown menu" do
        visit root_path

        find(".navbar-dropdown-trigger").click

        expect(page).to have_css(".navbar-dropdown-menu:not([hidden])")
      end

      it "sets aria-expanded to true" do
        visit root_path

        trigger = find(".navbar-dropdown-trigger")
        expect(trigger["aria-expanded"]).to eq("false")

        trigger.click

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

    context "after clicking the trigger again" do
      it "closes the menu" do
        find(".navbar-dropdown-trigger").click
        expect(page).to have_css(".navbar-dropdown-menu[hidden]", visible: :hidden)
      end
    end

    context "after clicking outside" do
      it "closes the menu" do
        find("body").click
        expect(page).to have_css(".navbar-dropdown-menu[hidden]", visible: :hidden)
      end
    end

    context "after pressing Escape" do
      it "closes the menu" do
        find("body").send_keys(:escape)
        expect(page).to have_css(".navbar-dropdown-menu[hidden]", visible: :hidden)
      end
    end
  end

  describe "menu content" do
    it "shows the user email in the dropdown header" do
      visit root_path
      find(".navbar-dropdown-trigger").click

      expect(page).to have_css(".navbar-dropdown-email", text: user.email)
    end

    it "shows account and sign out links" do
      visit root_path
      find(".navbar-dropdown-trigger").click

      expect(page).to have_link(I18n.t("nav.account"))
      expect(page).to have_button(I18n.t("nav.sign_out"))
    end
  end
end
