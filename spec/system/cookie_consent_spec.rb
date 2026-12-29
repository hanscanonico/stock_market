# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Cookie consent", :js do
  fake_posthog = <<~JS
    export default { config: {}, init() {}, identify() {}, capture() {}, set_config() {} }
  JS

  include_context "with posthog-js replaced", fake_posthog

  before { driven_by(:selenium_chrome_headless) }

  def stored_choice
    page.evaluate_script("localStorage.getItem('cookie_consent')")
  end

  def browser_cookies
    page.evaluate_script("document.cookie")
  end

  def analytics_loaded?
    page.evaluate_script("!!window.__posthogLoaded || !!document.querySelector('script[src*=\"googletagmanager\"]')")
  end

  def wait_for_analytics
    page.document.synchronize do
      raise Capybara::ExpectationNotMet, "analytics not loaded" unless analytics_loaded?
    end
  end

  def wait_for_analytics_to_stop
    page.document.synchronize do
      raise Capybara::ExpectationNotMet, "analytics still loaded" if analytics_loaded?
    end
  end

  def expect_banner_hidden
    expect(page).to have_css(".cookie-banner[hidden]", visible: :hidden)
  end

  context "with no choice stored" do
    before { visit root_path }

    it "offers Accept and Refuse side by side, with the same prominence", :aggregate_failures do
      within(".cookie-banner") do
        accept = find_button(I18n.t("cookie_consent.accept"))
        refuse = find_button(I18n.t("cookie_consent.decline"))

        expect(refuse[:class]).to eq(accept[:class])
        expect(refuse.native.size.height).to eq(accept.native.size.height)
        expect(refuse.native.location.y).to eq(accept.native.location.y)
      end
    end

    it "names the providers Accept loads instead of claiming nothing is shared", :aggregate_failures do
      within(".cookie-banner") do
        expect(page).to have_text("Google Analytics")
        expect(page).to have_text("PostHog")
        expect(page).to have_no_text("No personal data is shared")
      end
    end

    it "leads to what each of them gets, without waiting for an answer", :aggregate_failures do
      within(".cookie-banner") { click_link I18n.t("cookie_consent.details") }

      expect(page).to have_css("h1", text: "Privacy policy")
      expect(page).to have_css("h2#cookies", text: "Cookies")
      expect(find_by_id("cookies").evaluate_script("this.getBoundingClientRect().top"))
        .to be_between(find(".navbar-bar").rect.height, page.current_window.size.last / 2)
      expect(page).to have_css(".cookie-banner:not([hidden])")
    end

    context "with a wide screen" do
      before { create(:arena_backtest, :example, example_key: "dip_in_uptrend", example_symbol: "AAPL") }

      after { clear_emulated_width }

      it "stands beside the test that the home page shows, not over it", :aggregate_failures do
        [1280, 1440].each do |width|
          emulate_width(width)
          visit root_path
          banner = find(".cookie-banner").rect

          expect(banner.x).to eq(find(".home-hero-headline").rect.x)
          expect(banner.x + banner.width).to be < find_by_id("tested_idea").rect.x
        end
      end
    end

    it "leaves the page readable and usable behind the banner", :aggregate_failures do
      click_link I18n.t("footer.about")

      expect(page).to have_current_path(about_path)
    end

    context "with a phone screen" do
      def footer_links_under_the_banner
        page.evaluate_script(<<~JS)
          (() => {
            window.scrollTo({ top: document.documentElement.scrollHeight, behavior: "instant" });
            const middle = (el) => { const box = el.getBoundingClientRect(); return [box.x + box.width / 2, box.y + box.height / 2] };
            return [...document.querySelectorAll(".site-footer a, .site-footer button")]
              .filter((el) => document.elementFromPoint(...middle(el))?.closest(".cookie-banner"))
              .map((el) => el.textContent.trim());
          })()
        JS
      end

      before do
        emulate_width(390)
        visit root_path
      end

      after { clear_emulated_width }

      it "follows the screen, then takes its own space below the footer", :aggregate_failures do
        expect(page).to have_css(".cookie-banner:not([hidden])")
        expect(page.evaluate_script("document.querySelector('.cookie-banner').getBoundingClientRect().bottom < window.innerHeight")).to be(true)
        expect(footer_links_under_the_banner).to be_empty
      end

      it "leaves five sixths of the screen to the page, with both answers on one line", :aggregate_failures do
        [root_path, "/fr"].each do |path|
          visit path
          refuse, accept = all(".cookie-banner button").map(&:rect)

          expect(find(".cookie-banner").rect.height).to be <= 844 / 6, path
          expect(refuse).to have_attributes(y: accept.y, width: be_within(1).of(accept.width))
        end
      end
    end

    it "loads no analytics and tells the server nothing", :aggregate_failures do
      expect(page).to have_css(".cookie-banner:not([hidden])")
      expect(analytics_loaded?).to be(false)
      expect(browser_cookies).not_to include("cookie_consent")
    end
  end

  describe "accepting" do
    it "hides the banner, loads analytics, and keeps the choice after a reload", :aggregate_failures do
      visit root_path

      click_button I18n.t("cookie_consent.accept")

      expect_banner_hidden
      wait_for_analytics
      expect(stored_choice).to eq("accepted")
      expect(browser_cookies).to include("cookie_consent=accepted")

      visit root_path
      expect_banner_hidden
    end

    it "asks Google for its tag, with the site's own id and a switch that follows the choice", :aggregate_failures do
      allow(GoogleAnalyticsSettings).to receive(:measurement_id).and_return("G-TEST")
      browser = page.driver.browser
      browser.execute_cdp("Network.enable")
      browser.execute_cdp("Network.setBlockedURLs", urls: ["*googletagmanager.com*"])
      visit root_path
      click_button I18n.t("cookie_consent.accept")

      expect(page).to have_css("script[src='https://www.googletagmanager.com/gtag/js?id=G-TEST']", visible: :all)
      expect(page.evaluate_script("window['ga-disable-G-TEST']")).to be(false)
      page.execute_script("localStorage.setItem('cookie_consent', 'refused')")
      expect(page.evaluate_script("window['ga-disable-G-TEST']")).to be(true)
    ensure
      browser.execute_cdp("Network.setBlockedURLs", urls: [])
      browser.execute_cdp("Network.disable")
    end
  end

  describe "refusing" do
    it "hides the banner, loads no analytics, and keeps the choice after a reload", :aggregate_failures do
      visit root_path

      click_button I18n.t("cookie_consent.decline")

      expect_banner_hidden
      expect(stored_choice).to eq("refused")
      expect(browser_cookies).to include("cookie_consent=refused")

      visit root_path
      expect_banner_hidden
      expect(analytics_loaded?).to be(false)
    end
  end

  describe "answering on a second page" do
    %w[accept decline].each do |answer|
      it "keeps the banner hidden on the way back to the first [#{answer}]", :aggregate_failures do
        visit root_path
        click_link I18n.t("footer.about")
        expect(page).to have_css("h1", text: "About VantageLedger")
        click_button I18n.t("cookie_consent.#{answer}")
        expect_banner_hidden
        page.go_back
        expect(page).to have_no_css("h1", text: "About VantageLedger")

        expect_banner_hidden
      end
    end
  end

  describe "answering elsewhere" do
    it "reaches the other tabs at once", :aggregate_failures do
      visit root_path
      other_tab = open_new_window
      within_window(other_tab) do
        visit root_path
        expect(page).to have_css(".cookie-banner:not([hidden])")
      end
      click_button I18n.t("cookie_consent.accept")

      within_window(other_tab) do
        expect_banner_hidden
        wait_for_analytics
      end
    end

    it "reaches a page that Back brings back as it was" do
      visit root_path
      page.execute_script(<<~JS)
        localStorage.setItem("cookie_consent", "refused")
        dispatchEvent(new PageTransitionEvent("pageshow", { persisted: true }))
      JS

      expect_banner_hidden
    end
  end

  describe "withdrawing consent from the footer" do
    it "reopens the banner, and refusing there stops analytics", :aggregate_failures do
      visit root_path
      click_button I18n.t("cookie_consent.accept")
      wait_for_analytics

      within(".site-footer") { click_button I18n.t("cookie_consent.settings") }
      within(".cookie-banner") { click_button I18n.t("cookie_consent.decline") }

      wait_for_analytics_to_stop
      expect_banner_hidden
      expect(browser_cookies).to include("cookie_consent=refused")
    end

    context "with PostHog still on its way" do
      include_context "with posthog-js replaced", <<~JS
        await new Promise((arrive) => { window.arrive = arrive })
        window.arrived = true
        #{fake_posthog}
      JS

      def wait_until(condition)
        page.document.synchronize { page.evaluate_script(condition) || raise(Capybara::ExpectationNotMet, condition) }
      end

      it "never starts it" do
        visit root_path
        click_button I18n.t("cookie_consent.accept")
        wait_until("window.arrive")
        within(".site-footer") { click_button I18n.t("cookie_consent.settings") }
        within(".cookie-banner") { click_button I18n.t("cookie_consent.decline") }
        page.execute_script("arrive()")
        wait_until("window.arrived")

        expect(analytics_loaded?).to be(false)
      end
    end
  end

  describe "counting the choices" do
    def wait_for_tally(answers)
      page.document.synchronize do
        raise Capybara::ExpectationNotMet, "tally not recorded yet" if ConsentTally.sum(:count) < answers
      end
    end

    def counted
      login_as(create(:user, role: "admin"), scope: :user)
      visit admin_consent_choices_path
      all("[data-consent-count]").to_h { |node| [node["data-consent-count"], node.text] }
    end

    it "counts a click on Refuse" do
      visit root_path
      click_button I18n.t("cookie_consent.decline")
      wait_for_tally(1)

      expect(counted).to eq("accepted" => "0", "refused" => "1")
    end

    it "counts a withdrawal as a refusal after the acceptance" do
      visit root_path
      click_button I18n.t("cookie_consent.accept")
      wait_for_analytics
      within(".site-footer") { click_button I18n.t("cookie_consent.settings") }
      within(".cookie-banner") { click_button I18n.t("cookie_consent.decline") }
      wait_for_tally(2)

      expect(counted).to eq("accepted" => "1", "refused" => "1")
    end

    it "counts nothing for a visitor who has not chosen" do
      visit root_path
      expect(page).to have_css(".cookie-banner:not([hidden])")

      expect(counted).to eq("accepted" => "0", "refused" => "0")
    end
  end

  context "with the choice removed from the browser" do
    it "shows the banner again and stops telling the server" do
      visit root_path
      click_button I18n.t("cookie_consent.accept")
      expect(browser_cookies).to include("cookie_consent=accepted")

      page.execute_script("localStorage.removeItem('cookie_consent')")
      visit root_path

      expect(page).to have_css(".cookie-banner:not([hidden])")
      expect(browser_cookies).not_to include("cookie_consent")
    end
  end
end
