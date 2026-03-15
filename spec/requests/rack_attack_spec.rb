# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Rack::Attack throttling", type: :request do
  before do
    Rack::Attack.enabled = true
    Rack::Attack.reset!
  end

  after do
    Rack::Attack.reset!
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
end
