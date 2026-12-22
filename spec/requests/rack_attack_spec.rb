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
  end
end
