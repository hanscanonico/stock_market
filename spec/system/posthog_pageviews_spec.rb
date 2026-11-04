# frozen_string_literal: true

require "rails_helper"

RSpec.describe "PostHog pageviews", type: :system, js: true do
  fake_posthog = <<~JS
    await new Promise((resolve) => {
      const poll = setInterval(() => {
        if (localStorage.getItem("hold_posthog")) return
        clearInterval(poll)
        resolve()
      }, 20)
    })
    window.__posthogInits = 0
    export default {
      init() { window.__posthogInits++ },
      identify() {},
      capture(event) {
        if (event !== "$pageview") return
        const pageviews = JSON.parse(sessionStorage.getItem("pageviews") || "[]")
        pageviews.push({ path: location.pathname + location.search, title: document.title })
        sessionStorage.setItem("pageviews", JSON.stringify(pageviews))
      }
    }
  JS

  around do |example|
    importmap = Rails.application.importmap
    real_pin = importmap.packages.fetch("posthog-js").path
    ENV["POSTHOG_KEY"] = "phc_test"
    importmap.pin "posthog-js", to: "data:text/javascript,#{ERB::Util.url_encode(fake_posthog)}"
    example.run
  ensure
    ENV.delete("POSTHOG_KEY")
    importmap.pin "posthog-js", to: real_pin
  end

  before { driven_by(:selenium_chrome_headless) }

  def land_with_consent(path = root_path)
    visit path
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
    visit path
    wait_for_posthog
  end

  def wait_for_posthog
    page.document.synchronize do
      raise Capybara::ExpectationNotMet, "PostHog not loaded" unless page.evaluate_script("window.__posthogLoaded")
    end
  end

  def turbo_visit(path)
    page.execute_script("Turbo.visit(#{path.to_json})")
  end

  def recorded_pageviews
    page.evaluate_script("JSON.parse(sessionStorage.getItem('pageviews') || '[]')")
  end

  def pageview_paths
    recorded_pageviews.pluck("path")
  end

  def expect_pageview_paths(*paths)
    page.document.synchronize do
      raise Capybara::ExpectationNotMet, "pageviews were #{pageview_paths}" unless pageview_paths == paths
    end
  end

  context "with consent given" do
    it "records one pageview per Turbo visit, never one for the landing page" do
      land_with_consent

      click_link I18n.t("nav.screener")
      expect(page).to have_current_path(screeners_path)
      click_link I18n.t("nav.articles")
      expect(page).to have_current_path(articles_path)

      expect_pageview_paths(screeners_path, articles_path)
    end

    # Turbo sends this at readyState complete, which on a slow page comes after PostHog has loaded.
    it "ignores the turbo:load of the initial page load, which init already recorded" do
      land_with_consent

      page.execute_script(<<~JS)
        document.dispatchEvent(new CustomEvent("turbo:load", { detail: { url: location.href, timing: {} } }))
      JS
      click_link I18n.t("nav.screener")

      expect_pageview_paths(screeners_path)
    end

    it "records the title of the page the visit rendered, not the one it left" do
      land_with_consent

      click_link I18n.t("nav.screener")
      expect_pageview_paths(screeners_path)

      expect(recorded_pageviews.first["title"]).to include(I18n.t("seo.screener.title"))
    end

    it "records a browser back navigation" do
      land_with_consent

      click_link I18n.t("nav.screener")
      expect_pageview_paths(screeners_path)
      page.go_back

      expect_pageview_paths(screeners_path, root_path)
    end

    it "records a redirected visit once, at its destination" do
      land_with_consent

      turbo_visit(watchlist_path)
      expect(page).to have_current_path(new_user_session_path)
      click_link I18n.t("nav.screener")

      expect_pageview_paths(new_user_session_path, screeners_path)
    end

    it "records a form submission that redirects once, at its destination" do
      user = create(:user)
      land_with_consent(new_user_session_path)

      fill_in "user[email]", with: user.email
      fill_in "user[password]", with: user.password
      click_button I18n.t("devise.sessions.new.sign_in_button")

      expect_pageview_paths(root_path)
    end

    it "records a Turbo Frame navigation that advances the URL" do
      land_with_consent(alpha_arena_path)

      click_link I18n.t("arena.horizons.year")

      expect_pageview_paths(alpha_arena_path(horizon: "year"))
    end

    # Changing the tracked stylesheet is what a deploy looks like to Turbo: it hard-reloads the visit.
    it "leaves a stale-asset reload to init, which records the reloaded page" do
      land_with_consent
      page.execute_script(<<~JS)
        window.__beforeReload = true
        document.querySelector('link[data-turbo-track="reload"]').href += "?deployed=1"
      JS

      click_link I18n.t("nav.screener")
      page.document.synchronize do
        raise Capybara::ExpectationNotMet, "no reload" if page.evaluate_script("window.__beforeReload")
      end
      expect(page).to have_current_path(screeners_path)
      wait_for_posthog
      click_link I18n.t("nav.articles")

      expect_pageview_paths(articles_path)
    end

    context "with a visit landing while PostHog is still loading" do
      it "initialises PostHog once and records later visits once" do
        visit root_path
        page.execute_script(<<~JS)
          localStorage.setItem('cookie_consent', 'accepted')
          localStorage.setItem('hold_posthog', '1')
        JS
        visit root_path
        turbo_visit(screeners_path)
        expect(page).to have_current_path(screeners_path)
        page.execute_script("localStorage.removeItem('hold_posthog')")
        wait_for_posthog

        click_link I18n.t("nav.articles")
        expect(page).to have_current_path(articles_path)

        expect_pageview_paths(articles_path)
        expect(page.evaluate_script("window.__posthogInits")).to eq(1)
      end
    end
  end

  context "without consent" do
    it "records nothing until the visitor accepts, then records later visits" do
      visit root_path
      turbo_visit(screeners_path)
      expect(page).to have_current_path(screeners_path)
      expect(pageview_paths).to eq([])

      click_button I18n.t("cookie_consent.accept")
      wait_for_posthog
      click_link I18n.t("nav.articles")

      expect_pageview_paths(articles_path)
    end
  end
end
