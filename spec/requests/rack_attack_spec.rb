# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Rack::Attack throttling" do
  include ActiveSupport::Testing::TimeHelpers

  let!(:original_store) { Rack::Attack.cache.store }

  before do
    # Rails.cache is a null_store in test and cannot count requests.
    Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
    Rack::Attack.enabled = true
    Rack::Attack.reset!
    # Counters bucket by Time.now.to_i / period; a boundary rolling over mid-example would split the windows.
    freeze_time
  end

  after do
    Rack::Attack.reset!
    Rack::Attack.cache.store = original_store
  end

  describe "consent choice throttle" do
    it "returns 429 after exceeding the IP-based limit" do
      11.times { post "/consent_choices", params: { choice: "accepted" } }

      expect(response).to have_http_status(:too_many_requests)
    end
  end

  describe "email at the next cross throttle" do
    it "returns 429 after exceeding the hourly IP-based limit" do
      6.times { post "/cross-emails", params: { email: "reader@example.com", symbol: "^GSPC" } }

      expect(response).to have_http_status(:too_many_requests)
    end

    it "counts the addresses of one IPv6 network together, and another network apart", :aggregate_failures do
      6.times { |i| post "/cross-emails", params: { email: "r@example.com" }, env: { "REMOTE_ADDR" => "2001:db8:1:2::#{i + 1}" } }
      expect(response).to have_http_status(:too_many_requests)

      post "/cross-emails", params: { email: "r@example.com" }, env: { "REMOTE_ADDR" => "2001:db8:1:3::1" }
      expect(response).not_to have_http_status(:too_many_requests)
    end
  end

  describe "assistant registration throttle" do
    it "returns 429 after exceeding the hourly IP-based limit", :assistant_sign_in do
      21.times { register_assistant }

      expect(response).to have_http_status(:too_many_requests)
      expect(Doorkeeper::Application.count).to eq(20)
    end
  end

  describe "login throttle" do
    it "returns 429 after exceeding IP-based limit" do
      21.times do
        post "/users/sign_in", params: { user: { email: "test@example.com", password: "wrong" } }
      end

      expect(response).to have_http_status(:too_many_requests)
    end
  end

  describe "signup throttle" do
    it "returns 429 after exceeding the hourly IP-based limit" do
      6.times do |n|
        post "/users", params: { user: { email: "bot#{n}@example.com", password: "password123" } }
      end

      expect(response).to have_http_status(:too_many_requests)
    end
  end

  describe "password reset throttle" do
    it "returns 429 after exceeding limit" do
      6.times do
        post "/users/password", params: { user: { email: "test@example.com" } }
      end

      expect(response).to have_http_status(:too_many_requests)
    end
  end

  describe "simulation throttle" do
    let(:simulation_params) { { asset_symbol: "AAPL", amount: "100", start_date: "2024-01-01" } }

    it "returns 429 after exceeding IP-based limit" do
      11.times do
        get "/investment_simulations", params: simulation_params
      end

      expect(response).to have_http_status(:too_many_requests)
    end

    it "does not throttle plain page views without simulation params" do
      11.times do
        get "/investment_simulations"
      end

      expect(response).to have_http_status(:ok)
    end

    context "with the French page" do
      it "returns 429 after exceeding IP-based limit" do
        11.times do
          get "/fr/investment_simulations", params: simulation_params
        end

        expect(response).to have_http_status(:too_many_requests)
      end

      it "shares one count with the English page" do
        5.times { get "/investment_simulations", params: simulation_params }
        5.times { get "/fr/investment_simulations", params: simulation_params }
        get "/fr/investment_simulations", params: simulation_params

        expect(response).to have_http_status(:too_many_requests)
      end

      it "does not throttle plain page views without simulation params" do
        11.times do
          get "/fr/investment_simulations"
        end

        expect(response).to have_http_status(:ok)
      end
    end

    it "counts HEAD requests, which run the simulation too" do
      10.times { head "/investment_simulations", params: simulation_params }
      get "/investment_simulations", params: simulation_params

      expect(response).to have_http_status(:too_many_requests)
    end
  end

  describe "own pair throttle" do
    let(:pair) { { symbol: "^GSPC", start: "2021-06-01", other: "2018-03-01" } }

    it "answers 429 past 30 pairs a minute from one address", :aggregate_failures do
      30.times { get "/then-and-now", params: pair }
      expect(response).to have_http_status(:ok)

      get "/fr/then-and-now", params: pair
      expect(response).to have_http_status(:too_many_requests)
    end

    it "counts the addresses of one IPv6 network together, and another network apart", :aggregate_failures do
      31.times { |i| get "/then-and-now", params: pair, env: { "REMOTE_ADDR" => "2001:db8:1:2::#{i + 1}" } }
      expect(response).to have_http_status(:too_many_requests)

      get "/then-and-now", params: pair, env: { "REMOTE_ADDR" => "2001:db8:1:3::1" }
      expect(response).to have_http_status(:ok)
    end

    it "leaves the page without a pair, and the ready pairs, alone", :aggregate_failures do
      31.times { get "/then-and-now" }
      expect(response).to have_http_status(:ok)

      31.times { get "/then-and-now/stock-market-vs-1987" }
      expect(response).to have_http_status(:ok)
    end
  end

  describe "one count per page, however its address is written" do
    endings = [".html", ".json", "/"]

    {
      "/users/sign_in" => [20, { user: { password: "wrong" } }],
      "/users" => [5, { user: { password: "password123" } }],
      "/users/password" => [5, { user: { email: "test@example.com" } }],
      "/users/confirmation" => [5, { user: { email: "test@example.com" } }],
      "/users/unlock" => [5, { user: { email: "test@example.com" } }],
      "/consent_choices" => [10, { choice: "accepted" }],
      "/push_subscription" => [10, { push_subscription: { endpoint: "https://fcm.googleapis.com/a" } }]
    }.each do |path, (limit, params)|
      it "counts #{path} with and without a format" do
        limit.times { |n| post "#{path}#{endings[n % 3]}", params: params }
        expect(response).not_to have_http_status(:too_many_requests)

        post path, params: params
        expect(response).to have_http_status(:too_many_requests)
      end
    end

    it "counts the attempts on one account with and without a format" do
      10.times { post "/users/sign_in.html", params: { user: { email: "test@example.com", password: "wrong" } } }
      post "/users/sign_in", params: { user: { email: "Test@example.com", password: "wrong" } }

      expect(response).to have_http_status(:too_many_requests)
    end

    it "counts the simulator with and without a format, in both languages" do
      params = { asset_symbol: "AAPL", amount: "100", start_date: "2024-01-01" }
      5.times { get "/investment_simulations.html", params: params }
      5.times { get "/fr/investment_simulations.html", params: params }
      get "/investment_simulations", params: params

      expect(response).to have_http_status(:too_many_requests)
    end
  end

  describe "the answer" do
    # Ten seconds into the minute of the limit.
    before { travel_to Time.zone.at(1_800_000_010) }

    def html = response.parsed_body

    def simulate_too_often(path = "/investment_simulations", **)
      11.times { get path, params: { asset_symbol: "AAPL", amount: "100" }, ** }
      expect(response).to have_http_status(:too_many_requests)
    end

    it "is a page that says how long to wait and links to the same address", :aggregate_failures do
      simulate_too_often

      expect(response.headers["Retry-After"]).to eq("50")
      expect(html.at_css("h1").text).to eq("Too many requests in a row")
      expect(html.at_css("main").text).to include("You can try again in 1 minute.")
      expect(html.at_css(".navbar a[href='/articles']")).to be_present
      expect(html.at_css("main a.btn")["href"]).to eq("http://www.example.com/investment_simulations?asset_symbol=AAPL&amount=100")
    end

    it "speaks the language of the address, or the browser's where the address has none", :aggregate_failures do
      french = { headers: { "Accept-Language" => "fr-FR" } }
      simulate_too_often("/fr/investment_simulations")
      expect(html.at_css("main").text).to include("Trop de demandes d'affilée", "Vous pourrez réessayer dans 1 minute.")

      simulate_too_often(**french)
      expect(html.at_css("html")["lang"]).to eq("en")

      # The second address has a form's answer only, no page.
      { "/users/sign_in" => 20, "/users/password" => 5 }.each do |path, limit|
        (limit + 1).times { post path, params: { user: { email: "a@example.com", password: "wrong" } }, **french }
        expect(html.at_css("html")["lang"]).to eq("fr"), path
      end
    end

    it "leads a form back to its page, or leaves the page alone if Turbo sent it", :aggregate_failures do
      page = "http://www.example.com/users/password/new"
      6.times { post "/users/password", params: { user: { email: "a@example.com" } }, headers: { "Referer" => page } }

      expect(response).to have_http_status(:too_many_requests)
      expect(html.at_css("main a.btn")["href"]).to eq(page)

      post "/users/password", params: { user: { email: "a@example.com" } }, headers: by_turbo
      expect(response).to have_http_status(:too_many_requests)
      expect(error_message.text).to eq("Too many requests in a row. You can try again in 1 minute.")
    end

    it "stays short for a script, and says how long to wait too", :aggregate_failures do
      simulate_too_often(headers: { "Accept" => "application/json" })
      expect(response.parsed_body).to eq("status" => 429, "error" => "Too Many Requests")
      expect(response.headers["Retry-After"]).to eq("50")

      simulate_too_often(headers: { "Accept" => "*/*" })
      expect(html.at_css("h1").text).to eq("Too many requests in a row")
      expect(html.at_css(".navbar")).to be_nil
    end
  end

  it "limits the previews of an alert, which each work a year of an indicator out" do
    121.times { get "/indicator_alerts/preview" }
    expect(response).to have_http_status(:too_many_requests)
  end
end
