# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Mobile navbar", :js do
  let(:nav_links) do
    %w[strategies screener alerts investment_simulation alpha_arena assets articles].map { |key| I18n.t("nav.#{key}") }
  end

  def emulate_phone(width) = emulate_screen(width, mobile: true)

  def emulate_screen(width, height: 800, mobile: false)
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride",
                                    width: width, height: height, deviceScaleFactor: 1, mobile: mobile)
  end

  def focused_text = page.evaluate_script("document.activeElement.textContent.trim()")

  def layout_width = page.evaluate_script("document.documentElement.scrollWidth")
  def viewport_width = page.evaluate_script("window.innerWidth")
  def content_width = page.evaluate_script("document.documentElement.clientWidth")

  def offscreen_navbar_controls
    page.evaluate_script(<<~JS)
      [...document.querySelectorAll(".navbar a, .navbar button")]
        .filter((el) => el.checkVisibility() && el.getBoundingClientRect().right > window.innerWidth)
        .map((el) => el.textContent.trim())
    JS
  end

  def menu_toggle = find("button[aria-controls='navbar-links']")

  after { page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride") }

  [390, 500].each do |width|
    context "on a #{width} px phone" do
      before do
        emulate_phone(width)
        visit root_path
      end

      it "keeps the whole nav on screen, closed and open", :aggregate_failures do
        expect(viewport_width).to eq(width)
        expect(layout_width).to eq(width)
        expect(offscreen_navbar_controls).to be_empty
        expect(page).to have_no_css("#navbar-links")

        menu_toggle.click

        within("#navbar-links") { nav_links.each { |label| expect(page).to have_link(label) } }
        expect(offscreen_navbar_controls).to be_empty
      end
    end
  end

  [320, 360].each do |width|
    context "on a #{width} px phone in French, whose sign-up links are the longest" do
      before do
        emulate_phone(width)
        visit root_path(locale: :fr)
      end

      it "keeps the menu button on screen, with the sign-in link in the menu", :aggregate_failures do
        expect(page).to have_link(I18n.t("nav.sign_up", locale: :fr))
        expect(page).to have_no_link(I18n.t("nav.sign_in", locale: :fr))
        expect(layout_width).to eq(width)
        expect(offscreen_navbar_controls).to be_empty

        menu_toggle.click
        click_link I18n.t("nav.sign_in", locale: :fr)
        expect(page).to have_current_path(new_user_session_path)
      end
    end
  end

  context "with the menu open" do
    before do
      emulate_phone(390)
      visit root_path
      menu_toggle.click
      find_by_id("navbar-links")
    end

    it "closes on the toggle, Escape and an outside click", :aggregate_failures do
      menu_toggle.click
      expect(page).to have_no_css("#navbar-links")
      expect(menu_toggle["aria-expanded"]).to eq("false")

      menu_toggle.click
      expect(menu_toggle["aria-expanded"]).to eq("true")
      find("body").send_keys(:escape)
      expect(page).to have_no_css("#navbar-links")

      menu_toggle.click
      find_by_id("navbar-links")
      find(".footer-tagline").click
      expect(page).to have_no_css("#navbar-links")
    end

    it "puts the opened links next in keyboard order and returns focus on Escape", :aggregate_failures do
      menu_toggle.send_keys(:tab)
      expect(focused_text).to start_with("Test a strategy")

      find("body").send_keys(:escape)
      expect(page).to have_no_css("#navbar-links")
      expect(page.evaluate_script("document.activeElement.getAttribute('aria-controls')")).to eq("navbar-links")
    end

    it "follows a link from the menu" do
      within("#navbar-links") { click_link I18n.t("nav.screener") }

      expect(page).to have_current_path(screeners_path)
    end

    it "says under each name what the page does", :aggregate_failures do
      expect(find("#navbar-links a", text: "Find stocks")).to have_text("Those that meet your condition today")
      expect(find("#navbar-links a", text: "Pricing")).to have_text("Free, or €5 a month without limits")
      expect(all("#navbar-links .navbar-link-about").map(&:text)).to all(be_present)
    end
  end

  # Turbo copies the page as the answer arrives, before its turbo:before-cache event.
  context "with a page filtered while the menu was open" do
    before { emulate_phone(390) }

    it "comes back with the menu closed" do
      visit instrument_path(create(:stock_value).asset.symbol)
      wait_for_turbo do
        page.execute_script(<<~JS)
          document.querySelector(".chart-settings [type=submit]").click()
          document.querySelector("button[aria-controls='navbar-links']").click()
        JS
      end
      wait_for_turbo { page.go_back }

      expect(menu_toggle["aria-expanded"]).to eq("false")
      expect(page).to have_no_css("#navbar-links")
    end
  end

  context "with a page the browser kept whole, left with both menus open" do
    before do
      login_as(create(:user, confirmed_at: Time.current), scope: :user)
      emulate_phone(390)
      visit root_path
      visit instruments_path
      page.execute_script("window.kept = true")
      menu_toggle.click
      find_by_id("navbar-links")
      find(".navbar-dropdown-trigger").click
      find_link(I18n.t("nav.account"))
    end

    it "comes back with them closed", :aggregate_failures do
      page.go_back
      expect(page).to have_current_path(root_path)
      page.go_forward
      expect(page).to have_current_path(instruments_path)

      expect(page.evaluate_script("window.kept")).to be(true)
      expect(page).to have_no_css("#navbar-links")
      expect(page).to have_no_link(I18n.t("nav.account"))
    end
  end

  context "with a signed-in user on a phone" do
    before do
      login_as(create(:user, confirmed_at: Time.current), scope: :user)
      emulate_phone(390)
      visit root_path
    end

    it "keeps the links and the account menu, with the watchlist, reachable", :aggregate_failures do
      expect(offscreen_navbar_controls).to be_empty

      menu_toggle.click
      expect(page).to have_link(I18n.t("nav.alpha_arena"))

      find(".navbar-dropdown-trigger").click
      expect(page).to have_link(I18n.t("watchlist.title")).and have_link(I18n.t("nav.account"))
      expect(offscreen_navbar_controls).to be_empty
    end
  end

  context "with a signed-in user on a phone held sideways" do
    before do
      login_as(create(:user, confirmed_at: Time.current), scope: :user)
      emulate_screen(844, height: 390, mobile: true)
      visit root_path
    end

    # The bar stays at the top as the page scrolls: the end of a longer menu would never come into view.
    it "scrolls the account menu down to its last line" do
      find(".navbar-dropdown-trigger").click
      page.execute_script("document.querySelector('.navbar-dropdown-menu').scrollTo(0, 1000)")

      last_line = page.evaluate_script("document.querySelector('.navbar-dropdown-item--danger').getBoundingClientRect().bottom")
      expect(last_line).to be_between(100, 390)
    end
  end

  context "without an account, around the collapse breakpoint" do
    { 768 => 1, 769 => 0 }.each do |width, menu_buttons|
      it "stays inside a #{width} px screen, in both languages", :aggregate_failures do
        emulate_screen(width)

        I18n.available_locales.each do |locale|
          visit LocalizedPath.for("/", locale)
          expect(page).to have_css("button[aria-controls='navbar-links']", count: menu_buttons)
          expect(layout_width).to eq(content_width)
          expect(offscreen_navbar_controls).to be_empty
        end
      end
    end
  end

  context "with a signed-in user just above the collapse breakpoint" do
    before do
      login_as(create(:user, confirmed_at: Time.current), scope: :user)
      emulate_screen(769)
      visit root_path
    end

    it "fits every link on one row", :aggregate_failures do
      expect(viewport_width).to eq(769)
      expect(layout_width).to eq(content_width)
      expect(page).to have_link(I18n.t("nav.alpha_arena"))
      expect(page).to have_no_css("button[aria-controls='navbar-links']")
      expect(offscreen_navbar_controls).to be_empty
    end
  end

  context "on a desktop screen" do
    it "shows every link without a menu control", :aggregate_failures do
      emulate_screen(1400)
      visit root_path

      nav_links.each { |label| expect(page).to have_css("#navbar-links a", exact_text: label) }
      expect(page).to have_no_css("button[aria-controls='navbar-links']")
    end
  end
end
