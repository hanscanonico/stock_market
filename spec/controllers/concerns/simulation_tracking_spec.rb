# frozen_string_literal: true

require "rails_helper"

RSpec.describe SimulationTracking, type: :controller do
  controller(ApplicationController) do
    include SimulationTracking

    def index
      render plain: "ok"
    end
  end

  before do
    routes.draw { get "index" => "anonymous#index" }
  end

  describe "#simulation_count" do
    context "when no cookie is set" do
      it "returns 0" do
        get :index
        expect(controller.simulation_count).to eq(0)
      end
    end

    it "returns count from cookie" do
      cookies[:investment_simulation_count] = {
        count: 3,
        date: Date.current.to_s
      }.to_json

      get :index
      expect(controller.simulation_count).to eq(3)
    end

    context "when cookie date is different from today" do
      it "returns 0" do
        cookies[:investment_simulation_count] = {
          count: 5,
          date: Date.yesterday.to_s
        }.to_json

        get :index
        expect(controller.simulation_count).to eq(0)
      end
    end

    context "when cookie is invalid JSON" do
      it "returns 0" do
        cookies[:investment_simulation_count] = "invalid json"

        get :index
        expect(controller.simulation_count).to eq(0)
      end
    end
  end

  describe "#simulation_limit_reached?" do
    context "when user is anonymous" do
      context "when count is below limit" do
        it "returns false" do
          cookies[:investment_simulation_count] = {
            count: 3,
            date: Date.current.to_s
          }.to_json

          get :index
          expect(controller.simulation_limit_reached?).to eq(false)
        end
      end

      context "when count is at limit" do
        it "returns true" do
          cookies[:investment_simulation_count] = {
            count: 5,
            date: Date.current.to_s
          }.to_json

          get :index
          expect(controller.simulation_limit_reached?).to eq(true)
        end
      end

      context "when count exceeds limit" do
        it "returns true" do
          cookies[:investment_simulation_count] = {
            count: 10,
            date: Date.current.to_s
          }.to_json

          get :index
          expect(controller.simulation_limit_reached?).to eq(true)
        end
      end

      context "when count is 0" do
        it "returns false" do
          get :index
          expect(controller.simulation_limit_reached?).to eq(false)
        end
      end
    end
  end

  describe "#remaining_simulations" do
    context "when user is anonymous" do
      context "when under limit" do
        it "returns remaining count" do
          cookies[:investment_simulation_count] = {
            count: 3,
            date: Date.current.to_s
          }.to_json

          get :index
          expect(controller.remaining_simulations).to eq(2)
        end
      end

      context "when at limit" do
        it "returns 0" do
          cookies[:investment_simulation_count] = {
            count: 5,
            date: Date.current.to_s
          }.to_json

          get :index
          expect(controller.remaining_simulations).to eq(0)
        end
      end

      context "when over limit" do
        it "returns 0" do
          cookies[:investment_simulation_count] = {
            count: 10,
            date: Date.current.to_s
          }.to_json

          get :index
          expect(controller.remaining_simulations).to eq(0)
        end
      end

      context "when count is 0" do
        it "returns 5" do
          get :index
          expect(controller.remaining_simulations).to eq(5)
        end
      end
    end
  end

  describe "#simulation_limit_message" do
    context "when under limit" do
      it "returns message with remaining count" do
        cookies[:investment_simulation_count] = {
          count: 3,
          date: Date.current.to_s
        }.to_json

        get :index
        expect(controller.simulation_limit_message).to include("2")
        expect(controller.simulation_limit_message).to include("remaining")
      end
    end

    context "when limit reached" do
      it "returns sign up message" do
        cookies[:investment_simulation_count] = {
          count: 5,
          date: Date.current.to_s
        }.to_json

        get :index
        expect(controller.simulation_limit_message).to include("Sign up")
        expect(controller.simulation_limit_message).to include("account")
      end
    end
  end
end
