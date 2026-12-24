# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A wrong address" do
  include ActiveSupport::Testing::TimeHelpers

  def html = response.parsed_body

  it "answers with the site's own page, kept out of search engines", :aggregate_failures do
    get "/nope"

    expect(response).to have_http_status(:not_found)
    expect(html.at_css("h1").text).to eq("This page doesn't exist")
    expect(html.at_css(".navbar a[href='/articles']")).to be_present
    expect(html.at_css("meta[name=robots]")["content"]).to eq("noindex")
  end

  it "speaks the language of the address, whatever the browser's", :aggregate_failures do
    %w[/fr/nope /fr/instruments/ZZZZQ /fr/instruments/AAPL/indicators/nope /fr/articles/nope?page=2].each do |path|
      get path

      expect(response).to have_http_status(:not_found)
      expect(html.at_css("html")["lang"]).to eq("fr"), path
      expect(html.at_css("main form")["action"]).to eq("/fr/search"), path
    end

    get "/nope", headers: { "Accept-Language" => "fr-FR" }
    expect(html.at_css("html")["lang"]).to eq("en")
  end

  it "tells a form about something since deleted, and links to its page", :aggregate_failures do
    sign_in create(:user)
    page = "http://www.example.com/indicator_alerts"
    delete "/indicator_alerts/0", headers: by_turbo("Referer" => page)

    expect(response).to have_http_status(:not_found)
    expect(error_message.text).to eq("This no longer exists. Reload the page to see what has changed.")
    expect(error_message.at_css("a")["href"]).to eq(page)
  end

  context "with an address that has no language of its own" do
    def language_of(path, browser: nil)
      get path, headers: { "Accept-Language" => browser }.compact
      expect(response).to have_http_status(:not_found)
      html.at_css("html")["lang"]
    end

    it "speaks the browser's, like the pages found there", :aggregate_failures do
      gone = ["/alpha-arena/backtests/gone", "/unsubscribe/claude_trades/gone"]

      expect(gone.map { |path| language_of(path, browser: "fr-FR,fr;q=0.9") }).to eq(%w[fr fr])
      expect(gone.map { |path| language_of(path, browser: "de") }).to eq(%w[en en]), "a language the site doesn't have"
    end

    it "speaks the member's before the browser's" do
      sign_in create(:user, locale: "fr")

      expect(language_of("/alpha-arena/backtests/gone", browser: "en-US")).to eq("fr")
    end
  end

  it "answers the same page to an address ending in .turbo_stream", :aggregate_failures do
    allow(Sentry).to receive(:capture_exception)

    get "/fr/nope.turbo_stream"

    expect(response).to have_http_status(:not_found)
    expect(html.at_css("html")["lang"]).to eq("fr")
    expect(Sentry).not_to have_received(:capture_exception)
  end

  it "names the symbol and the assets it may have meant", :aggregate_failures do
    create(:stock, symbol: "AAPL", name: "Apple Inc.")

    get "/instruments/apple"

    expect(html.at_css("h1").text).to eq("No page for “apple”")
    expect(html.at_css("main a[href='/instruments/AAPL']").text.squish).to eq("Apple Inc. AAPL")
  end

  it "understands a mistyped symbol as the search does" do
    create(:stock, symbol: "MSFT", name: "Microsoft Corporation")

    get "/instruments/microsft"

    expect(html.at_css("main a[href='/instruments/MSFT']")).to be_present
  end

  it "offers the same address in the other language" do
    get "/fr/instruments/apple"

    expect(html.at_css("footer a[hreflang=en]")["href"]).to eq("/instruments/apple")
  end

  it "says so without suggestions for a symbol that looks like none", :aggregate_failures do
    get "/instruments/%3Cscript%3Ealert(1)%3C%2Fscript%3E"

    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include("<script>alert", "Did you mean")
  end

  it "names the readable part of a symbol holding a null byte", :aggregate_failures do
    create(:stock, symbol: "AAPL", name: "Apple Inc.")

    get "/instruments/apple%00"

    expect(html.at_css("h1").text).to eq("No page for “apple”")
    expect(html.at_css("main a[href='/instruments/AAPL']")).to be_present
  end

  it "suggests five assets at most, and reads % and _ as plain characters", :aggregate_failures do
    6.times { |i| create(:stock, symbol: "APP#{i}") }

    get "/instruments/app"
    expect(html.css("main a").count { |link| link["href"].start_with?("/instruments/APP") }).to eq(5)

    %w[/instruments/%25 /instruments/_].each do |path|
      get path
      expect(html.css("main a[href^='/instruments/APP']")).to be_empty, path
    end
  end

  it "answers old browsers and the www address in place", :aggregate_failures do
    allow(Rails.env).to receive(:production?).and_return(true)

    old_chrome = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/90.0.4430.93 Safari/537.36"
    get "http://www.vantage-ledger.com/nope", headers: { "User-Agent" => old_chrome }

    expect(response).to have_http_status(:not_found)
    expect(html.at_css("h1").text).to eq("This page doesn't exist")
  end

  context "with a member who accepted cookies" do
    let(:user) { create(:user) }

    before do
      cookies[:cookie_consent] = "accepted"
      post user_session_path, params: { user: { email: user.email, password: user.password } }
    end

    def expect_the_page_of_a_visitor
      get "/nope"

      expect(response).to have_http_status(:not_found)
      expect(html.at_css("h1")&.text).to eq("This page doesn't exist")
      expect(html.at_css(".navbar a[href='/users/sign_in']")).to be_present
    end

    it "keeps the menu of one who is signed in", :aggregate_failures do
      get "/nope"

      expect(response).to have_http_status(:not_found)
      expect(html.at_css(".navbar a[href='/watchlist']")).to be_present
    end

    it "answers as to a visitor after hours away", :aggregate_failures do
      travel_to(Devise.timeout_in.from_now + 1.minute) { expect_the_page_of_a_visitor }
    end

    it "answers as to a visitor once the account is locked", :aggregate_failures do
      user.lock_access!(send_instructions: false)

      expect_the_page_of_a_visitor
    end
  end

  it "leaves scripts to the static answer", :aggregate_failures do
    allow(Errors::NotFoundPage).to receive(:build).and_call_original

    ["*/*", ""].each { |accept| get "/nope", headers: { "Accept" => accept } }

    expect(response).to have_http_status(:not_found)
    expect(Errors::NotFoundPage).not_to have_received(:build)
  end

  it "leaves JSON and files to the static answer", :aggregate_failures do
    allow(Sentry).to receive(:capture_exception)

    get "/instruments/ZZZZ.json"
    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body).to eq("status" => 404, "error" => "Not Found")

    get "/missing.png"
    expect(response).to have_http_status(:not_found)
    expect(html.at_css(".navbar")).to be_nil
    expect(Sentry).not_to have_received(:capture_exception)
  end

  it "falls back to the static page if ours fails, and reports why", :aggregate_failures do
    allow(Errors::NotFoundPage).to receive(:build).and_raise(ActiveRecord::ConnectionNotEstablished)
    allow(Sentry).to receive(:capture_exception)
    allow(Rails.logger).to receive(:error)

    get "/nope"

    expect(response).to have_http_status(:not_found)
    expect(html.at_css(".navbar")).to be_nil
    expect(Sentry).to have_received(:capture_exception).with(ActiveRecord::ConnectionNotEstablished)
    expect(Rails.logger).to have_received(:error).with(/ErrorPages: .*ConnectionNotEstablished/)
  end

  it "leaves the other errors to their static page", :aggregate_failures do
    allow(Asset).to receive(:search).and_raise(ActionController::BadRequest)

    get "/instruments"

    expect(response).to have_http_status(:bad_request)
    expect(response.body).not_to include("This page doesn't exist")
  end
end
