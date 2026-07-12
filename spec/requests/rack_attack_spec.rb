# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Rack::Attack throttling", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  before do
    # The app backs rack-attack with Rails.cache, which is a null_store in the
    # test environment (and so can't track counters). Swap in a real in-memory
    # store for the duration of these throttle assertions.
    @original_store = Rack::Attack.cache.store
    Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
    Rack::Attack.enabled = true
    Rack::Attack.reset!
    # Rack::Attack buckets counters by Time.now.to_i / period. Freeze time so
    # a period boundary can't roll over mid-example and split the requests
    # across two counter windows, which would let the last request through.
    freeze_time
  end

  after do
    Rack::Attack.reset!
    Rack::Attack.cache.store = @original_store
  end

  describe "login throttle" do
    it "returns 429 after exceeding IP-based limit" do
      21.times do
        post "/users/sign_in", params: { user: { email: "test@example.com", password: "wrong" } }
      end

      expect(response.status).to eq(429)
    end
  end

  describe "password reset throttle" do
    it "returns 429 after exceeding limit" do
      6.times do
        post "/users/password", params: { user: { email: "test@example.com" } }
      end

      expect(response.status).to eq(429)
    end
  end

  describe "simulation throttle" do
    let(:simulation_params) { { asset_symbol: "AAPL", amount: "100", start_date: "2024-01-01" } }

    it "returns 429 after exceeding IP-based limit" do
      11.times do
        get "/investment_simulations", params: simulation_params
      end

      expect(response.status).to eq(429)
    end

    it "does not throttle plain page views without simulation params" do
      11.times do
        get "/investment_simulations"
      end

      expect(response.status).to eq(200)
    end
  end
end
