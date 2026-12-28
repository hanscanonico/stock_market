# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Libraries written by others", :js do
  let(:here) { page.evaluate_script("location.origin") }
  # The settings of our project at PostHog, as far as they call for another file.
  let(:project) do
    { capturePerformance: { web_vitals: true }, heatmaps: true, surveys: false,
      sessionRecording: { endpoint: "/s/", scriptConfig: { script: "posthog-recorder" } } }
  end

  def wait_until(condition)
    page.document.synchronize { page.evaluate_script(condition) || raise(Capybara::ExpectationNotMet, condition) }
  end

  # As a script of the page: Chrome tells the page nothing of a promise that fails in one of Selenium's.
  def run(script)
    page.execute_script(<<~JS, script)
      const element = document.createElement("script")
      element.nonce = document.querySelector("script[nonce]").nonce
      element.textContent = arguments[0]
      document.body.append(element)
    JS
  end

  def scripts
    page.evaluate_script("performance.getEntriesByType('resource').map(({ name }) => name).filter((name) => /\\.js\\b/.test(name))")
  end

  def sources = scripts.map { |script| script[%r{\Ahttps?://[^/]+}] }.uniq

  context "with PostHog's answers played" do
    before do
      allow(PosthogSettings).to receive_messages(key: "phc_test", host: "https://127.0.0.1:9")
      visit_with_answers
    end

    def visit_with_answers
      visit about_path
      page.execute_script(<<~JS, project)
        const [project] = arguments
        window.fetch = async (address) => new Response(JSON.stringify(/config/.test(address) ? project : {}))
      JS
    end

    def accept_cookies
      click_button I18n.t("cookie_consent.accept")
      wait_for_posthog
    end

    def refuse_cookies
      within(".site-footer") { click_button I18n.t("cookie_consent.settings") }
      click_button I18n.t("cookie_consent.decline")
    end

    # It would otherwise ignore everything that a browser driven by a test does.
    def wait_for_posthog
      run("import('posthog-js').then((library) => { window.library = library.default })")
      wait_until("window.library?.sessionRecording?.status === 'active'")
      page.execute_script("library.set_config({ opt_out_useragent_filter: true })")
    end

    def stored
      page.evaluate_script(<<~JS).grep(/\Aph_/)
        [...document.cookie.split("; "), ...Object.keys(localStorage), ...Object.keys(sessionStorage)]
      JS
    end

    def wait_until_nothing_is_stored
      page.document.synchronize { raise Capybara::ExpectationNotMet, stored.join(", ") if stored.any? }
    end

    def sent_name = page.evaluate_script("library.capture('a click')?.event")

    it "has it and its parts come from our own address alone, once cookies are accepted", :aggregate_failures do
      expect(scripts).not_to include(/posthog/)

      accept_cookies
      expect(scripts).to include(/recorder/, /web-vitals/, /dead-clicks/)

      run("__PosthogExtensions__.loadExternalDependency(library, 'toolbar', (refusal) => { window.refusal = refusal })")
      wait_until("window.refusal")
      expect(sources).to eq([here])
      expect(scripts).not_to include(/sentry/)
    end

    it "leaves nothing of it in the browser once they are refused again", :aggregate_failures do
      accept_cookies
      expect(stored).not_to be_empty
      refuse_cookies

      wait_until("!window.library && document.readyState === 'complete'")
      wait_until_nothing_is_stored
    end

    it "goes quiet in another tab too, and stores nothing there", :aggregate_failures do
      other_tab = open_new_window
      within_window(other_tab) { visit_with_answers }
      accept_cookies
      within_window(other_tab) do
        wait_for_posthog
        expect(sent_name).to eq("a click")
      end

      refuse_cookies
      wait_until("!window.library")
      within_window(other_tab) do
        wait_until_nothing_is_stored
        expect(sent_name).to be_nil
        expect(stored).to be_empty
      end
    end
  end

  context "with the error reports on" do
    before do
      allow(SentrySettings).to receive_messages(browser_dsn: "https://key@127.0.0.1:9/1", release: "abc123")
      visit about_path
      wait_until("window.Sentry?.getClient()")
      page.execute_script("window.sent = []; Sentry.getClient().on('beforeEnvelope', (envelope) => sent.push(envelope))")
    end

    def reports = page.evaluate_script("sent").map { |_header, items| items.first.last }
    def reported = reports.map { |report| report.dig("exception", "values", 0, "value") }

    it "reports what breaks and in which release, without the visitor's IP address or time zone", :aggregate_failures do
      run("throw new Error('Broken button')")
      wait_until("sent.length")

      expect(sources).to eq([here])
      expect(reported).to eq(["Broken button"])
      expect(reports.sole).to include("release" => "abc123", "sdk" => a_hash_including("settings" => { "infer_ip" => "never" }))
      expect(reports.sole.fetch("contexts", {})).not_to include("culture")
    end

    it "reports neither a lost connection nor a visit", :aggregate_failures do
      run("fetch('https://127.0.0.1:9/').catch((error) => { window.lost = error.message; throw error })")
      wait_until("window.lost === 'Failed to fetch'")
      click_link I18n.t("footer.support")
      expect(page).to have_current_path(support_path)
      run("Promise.reject(new Error('The next one'))")
      wait_until("sent.length")

      expect(reported).to eq(["The next one"])
    end
  end
end
