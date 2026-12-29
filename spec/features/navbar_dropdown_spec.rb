# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Navbar Dropdown", :js do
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

  it "leads to the member's own pages, and shows the open one", :aggregate_failures do
    visit root_path
    find(".navbar-dropdown-trigger").click
    within(".navbar-dropdown-menu") do
      expect(all("a.navbar-dropdown-item").map { |link| [link.text, URI(link[:href]).path] })
        .to eq([["My watchlist", watchlist_path], ["My alerts", indicator_alerts_path], ["Saved searches", saved_screeners_path],
                ["My agents", arena_agents_path], ["My backtests", arena_backtests_path], ["Account", edit_user_registration_path]])
      click_link "Saved searches"
    end

    expect(page).to have_css("h1", text: "Saved searches")
    find(".navbar-dropdown-trigger").click
    expect(all(".navbar-dropdown-item[aria-current=page]").map(&:text)).to eq(["Saved searches"])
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
      find("h1").click
      expect(page).to have_css(".navbar-dropdown-menu[hidden]", visible: :hidden)

      find(".navbar-dropdown-trigger").click
      find(".navbar-dropdown-menu:not([hidden])")
      find("body").send_keys(:escape)
      expect(page).to have_css(".navbar-dropdown-menu[hidden]", visible: :hidden)
    end
  end

  describe "closing the menu with Escape" do
    def press(key) = page.driver.browser.action.send_keys(key).perform

    before do
      visit root_path
      find(".navbar-dropdown-trigger").click
    end

    it "gives the focus back to the button from a link of the menu", :aggregate_failures do
      2.times { press(:tab) }
      expect(page).to have_css(".navbar-dropdown-item:focus", text: "My watchlist")

      press(:escape)
      expect(page).to have_css(".navbar-dropdown-menu[hidden]", visible: :hidden)
      expect(page).to have_css(".navbar-dropdown-trigger:focus")
    end

    it "leaves the focus where it is outside the menu", :aggregate_failures do
      page.execute_script("document.querySelector('.navbar a').focus()")
      press(:escape)

      expect(page).to have_css(".navbar-dropdown-menu[hidden]", visible: :hidden)
      expect(page).to have_css(".navbar a:focus")
    end
  end

  # Turbo copies the page as the answer arrives, before its turbo:before-cache event.
  describe "coming back to a page filtered with the menu open" do
    it "shows the menu closed", :aggregate_failures do
      visit instrument_path(create(:stock_value).asset.symbol)
      wait_for_turbo do
        page.execute_script(<<~JS)
          document.querySelector(".chart-settings [type=submit]").click()
          document.querySelector(".navbar-dropdown-trigger").click()
        JS
      end
      wait_for_turbo { page.go_back }

      expect(page).to have_css(".navbar-dropdown-menu[hidden]", visible: :hidden)
      expect(page).to have_css(".navbar-dropdown-trigger[aria-expanded='false']")
    end
  end

  describe "coming back to a page left with the menu open" do
    # The address changes before the page does, so only the heading tells which page is there.
    it "shows the menu closed", :aggregate_failures do
      visit root_path
      within("#navbar-links") { click_link I18n.t("nav.screener") }
      expect(page).to have_css("h1", text: I18n.t("ready_screens.headline"))
      find(".navbar-dropdown-trigger").click
      find(".navbar-dropdown-menu:not([hidden])")
      page.go_back
      expect(page).to have_no_css("h1", text: I18n.t("ready_screens.headline"))
      page.go_forward
      expect(page).to have_css("h1", text: I18n.t("ready_screens.headline"))

      expect(page).to have_css(".navbar-dropdown-menu[hidden]", visible: :hidden)
      expect(page).to have_css(".navbar-dropdown-trigger[aria-expanded='false']")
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

    it "keeps its entries within its own edges" do
      visit root_path
      find(".navbar-dropdown-trigger").click
      menu = find(".navbar-dropdown-menu").rect

      expect(all(".navbar-dropdown-item").map { |entry| entry.rect.x + entry.rect.width }).to all(be <= menu.x + menu.width)
    end
  end
end
