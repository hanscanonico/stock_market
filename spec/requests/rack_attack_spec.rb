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

  it "limits the previews of an alert, which each work a year of an indicator out" do
    121.times { get "/indicator_alerts/preview" }
    expect(response).to have_http_status(:too_many_requests)
  end
end
