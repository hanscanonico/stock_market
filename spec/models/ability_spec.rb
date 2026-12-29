# frozen_string_literal: true

require "rails_helper"
require "cancan/matchers"

RSpec.describe Ability do
  describe "backtest permissions" do
    let(:user) { create(:user) }

    it "lets a signed-in user, free plan included, run backtests" do
      expect(described_class.new(user)).to be_able_to(:create, Arena::Backtest)
    end

    it "keeps backtests from guests" do
      expect(described_class.new(nil)).not_to be_able_to(:create, Arena::Backtest)
    end
  end

  describe "admin permissions" do
    context "when user is admin" do
      let(:admin) { create(:user, role: "admin") }
      let(:ability) { described_class.new(admin) }

      it "can manage assets" do
        expect(ability).to be_able_to(:manage, Asset)
      end

      it "can access admin panel" do
        expect(ability).to be_able_to(:access, :admin_panel)
      end

      it "can still simulate investments" do
        expect(ability).to be_able_to(:simulate, :investment)
      end
    end

    context "when user is regular user" do
      let(:user) { create(:user, role: "user") }
      let(:ability) { described_class.new(user) }

      it "cannot manage assets" do
        expect(ability).not_to be_able_to(:manage, Asset)
      end

      it "cannot access admin panel" do
        expect(ability).not_to be_able_to(:access, :admin_panel)
      end
    end
  end

  describe "plan matrix" do
    let(:free_user) { create(:user) }
    let(:pro_user) { create(:user, :pro) }

    {
      [:compare_simulation, :investment] => { guest: true, free: true, pro: true },
      [:simulate, :investment] => { guest: true, free: true, pro: true },
      [:use_screener, :asset] => { guest: false, free: true, pro: true },
      [:create_indicator_alert, :asset] => { guest: false, free: true, pro: true },
      [:create_saved_screener, :asset] => { guest: false, free: true, pro: true },
      [:notify_saved_screener, :asset] => { guest: false, free: false, pro: true },
      [:create, Arena::Agent] => { guest: false, free: true, pro: true },
      [:publish, Arena::Agent] => { guest: false, free: false, pro: true },
      [:create, Arena::Follow] => { guest: false, free: true, pro: true }
    }.each do |(action, subject), expected|
      expected.each do |plan, allowed|
        it "#{allowed ? 'lets' : 'refuses'} a #{plan} #{action} #{subject}" do
          user = { guest: nil, free: free_user, pro: pro_user }.fetch(plan)
          expect(described_class.new(user).can?(action, subject)).to be(allowed)
        end
      end
    end

    context "with the free alert quota in use" do
      before do
        create(:indicator_alert, user: free_user)
        create(:indicator_alert, user: pro_user)
      end

      it "refuses a free user another alert" do
        expect(described_class.new(free_user)).not_to be_able_to(:create_indicator_alert, :asset)
      end

      it "lets a pro user add another alert" do
        expect(described_class.new(pro_user)).to be_able_to(:create_indicator_alert, :asset)
      end
    end

    context "with the free saved-screen quota in use" do
      before do
        create(:saved_screener, user: free_user)
        create(:saved_screener, user: pro_user)
      end

      it "refuses a free user another saved search" do
        expect(described_class.new(free_user)).not_to be_able_to(:create_saved_screener, :asset)
      end

      it "lets a pro user save another screen" do
        expect(described_class.new(pro_user)).to be_able_to(:create_saved_screener, :asset)
      end
    end

    context "with as many saved searches as fair use allows" do
      before do
        stub_const("Entitlement::MOST_SAVED_SCREENERS", 2)
        create_list(:saved_screener, 2, user: pro_user)
      end

      it "refuses a pro user another saved search" do
        expect(described_class.new(pro_user)).not_to be_able_to(:create_saved_screener, :asset)
      end
    end
  end

  describe "investment simulation permissions" do
    context "when user is logged in" do
      let(:user) { create(:user) }
      let(:ability) { described_class.new(user, simulation_count: 0) }

      it "can always simulate regardless of count" do
        expect(ability).to be_able_to(:simulate, :investment)
      end

      context "when count is at limit" do
        it "can still simulate" do
          ability_at_limit = described_class.new(user, simulation_count: 5)
          expect(ability_at_limit).to be_able_to(:simulate, :investment)
        end
      end

      context "when count exceeds limit" do
        it "can still simulate" do
          ability_over_limit = described_class.new(user, simulation_count: 10)
          expect(ability_over_limit).to be_able_to(:simulate, :investment)
        end
      end
    end

    context "when user is anonymous (guest)" do
      let(:ability) { described_class.new(nil, simulation_count: 0) }

      context "when count is 0" do
        it "can simulate" do
          expect(ability).to be_able_to(:simulate, :investment)
        end
      end

      context "when count is less than 5" do
        it "can simulate" do
          ability_under_limit = described_class.new(nil, simulation_count: 4)
          expect(ability_under_limit).to be_able_to(:simulate, :investment)
        end
      end

      context "when count is 5" do
        it "cannot simulate" do
          ability_at_limit = described_class.new(nil, simulation_count: 5)
          expect(ability_at_limit).not_to be_able_to(:simulate, :investment)
        end
      end

      context "when count exceeds 5" do
        it "cannot simulate" do
          ability_over_limit = described_class.new(nil, simulation_count: 10)
          expect(ability_over_limit).not_to be_able_to(:simulate, :investment)
        end
      end
    end

    context "edge cases" do
      it "handles nil simulation_count as 0" do
        ability = described_class.new(nil, simulation_count: nil)
        expect(ability).to be_able_to(:simulate, :investment)
      end

      it "handles missing simulation_count option" do
        ability = described_class.new(nil, {})
        expect(ability).to be_able_to(:simulate, :investment)
      end
    end
  end
end
