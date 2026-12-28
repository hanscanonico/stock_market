# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Content security policy" do
  def policy = response.headers["Content-Security-Policy"]
  def sources(directive) = policy[/#{directive} ([^;]+)/, 1].split
  def script_sources = sources("script-src")
  def nonce = script_sources.join(" ")[/'nonce-([^']{20,})'\z/, 1]

  # Data in a script tag, such as what search engines read, never runs and needs no nonce.
  def scripts = response.parsed_body.css("script:not([type='application/ld+json'])")

  it "lets a first visitor's page run its own scripts, and no others", :aggregate_failures do
    get root_path

    expect(scripts.size).to be >= 3
    expect(scripts.pluck("nonce").uniq).to eq([nonce])
    expect(response.parsed_body.css("link[rel=modulepreload]").pluck("nonce").uniq).to eq([nonce])
  end

  it "lets the scripts of our own address run, and those of others by their path alone", :aggregate_failures do
    get root_path
    others = script_sources.grep(/\Ahttp/)

    expect(script_sources - others).to eq(["'self'", "'nonce-#{nonce}'"])
    expect(others).to eq(["https://www.googletagmanager.com/gtag/"])
  end

  it "has everything else come from our own address, a Google image aside", :aggregate_failures do
    get root_path

    expect(sources("default-src")).to eq(["'self'"])
    expect(sources("style-src")).to eq(["'self'", "'unsafe-inline'"])
    expect(sources("img-src")).to eq(["'self'", "data:", "https://www.googletagmanager.com", "https://*.google-analytics.com"])
  end

  it "has data go to Google's analytics alone", :aggregate_failures do
    get root_path

    expect(sources("connect-src")).to eq(["'self'", "wss://vantage-ledger.com", "https://www.googletagmanager.com",
                                          "https://*.google-analytics.com", "https://*.analytics.google.com"])
  end

  context "with PostHog and Sentry on" do
    before do
      allow(PosthogSettings).to receive_messages(key: "phc_test", host: "https://eu.i.posthog.com")
      allow(SentrySettings).to receive_messages(browser_dsn: "https://key@o1.ingest.de.sentry.io/2", release: "abc123")
    end

    it "has data go to them too" do
      get root_path

      expect(sources("connect-src").last(3)).to eq(["https://eu.i.posthog.com", "https://*.posthog.com", "https://o1.ingest.de.sentry.io"])
    end
  end

  it "covers the error pages, the site's own and those of public/", :aggregate_failures do
    get "/nope", headers: { "Accept" => "text/html" }
    expect(response).to have_http_status(:not_found)
    expect(scripts.pluck("nonce").uniq).to eq([nonce])

    get "/nope", headers: { "Accept" => "*/*" }
    expect(response).to have_http_status(:not_found)
    expect(script_sources.first).to eq("'self'")
  end

  it "changes the nonce with every page, so that nobody can guess it" do
    nonces = Array.new(2) { get(root_path).then { nonce } }
    expect(nonces.compact.uniq.size).to eq(2)
  end

  it "keeps a page from being given another base address" do
    get root_path
    expect(policy).to include("base-uri 'none'")
  end
end
