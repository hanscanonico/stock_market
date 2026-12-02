# frozen_string_literal: true

require "rails_helper"
require "cancan/matchers"

RSpec.describe Ability, type: :model do
  describe "backtest permissions" do
    let(:user) { create(:user) }

    it "lets a signed-in user, free plan included, run backtests once the feature is on for them" do
      Flipper.enable_actor(:arena_backtests, user)

      expect(described_class.new(user)).to be_able_to(:create, Arena::Backtest)
    end

    it "keeps backtests from users the feature is off for, and from guests" do
      Flipper.enable_actor(:arena_backtests, user)

      expect(described_class.new(create(:user))).not_to be_able_to(:create, Arena::Backtest)
      expect(described_class.new(nil)).not_to be_able_to(:create, Arena::Backtest)
    end
  end

  describe "admin permissions" do
    context "when user is admin" do
      let(:admin) { create(:user, role: "admin") }
      let(:ability) { Ability.new(admin) }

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
      let(:ability) { Ability.new(user) }

      it "cannot manage assets" do
        expect(ability).not_to be_able_to(:manage, Asset)
      end

      it "cannot access admin panel" do
        expect(ability).not_to be_able_to(:access, :admin_panel)
      end
    end
  end

  describe "plan-gated asset abilities" do
    context "when user is a free (registered) user" do
      let(:user) { create(:user) }
      let(:ability) { Ability.new(user) }

      it "can view full history" do
        expect(ability).to be_able_to(:view_full_history, :asset)
      end

      it "can compare chart" do
        expect(ability).to be_able_to(:compare_chart, :asset)
      end

      it "can select currency" do
        expect(ability).to be_able_to(:select_currency, :asset)
      end

      it "can compare simulation" do
        expect(ability).to be_able_to(:compare_simulation, :investment)
      end

      it "can view sma" do
        expect(ability).to be_able_to(:view_sma, :asset)
      end

      it "can select sma period" do
        expect(ability).to be_able_to(:select_sma_period, :asset)
      end
    end

    context "when user is a pro user" do
      let(:user) { create(:user, :pro) }
      let(:ability) { Ability.new(user) }

      it "can view full history" do
        expect(ability).to be_able_to(:view_full_history, :asset)
      end

      it "can compare chart" do
        expect(ability).to be_able_to(:compare_chart, :asset)
      end

      it "can select currency" do
        expect(ability).to be_able_to(:select_currency, :asset)
      end

      it "can compare simulation" do
        expect(ability).to be_able_to(:compare_simulation, :investment)
      end

      it "can view sma" do
        expect(ability).to be_able_to(:view_sma, :asset)
      end

      it "can select sma period" do
        expect(ability).to be_able_to(:select_sma_period, :asset)
      end
    end

    context "when user is a guest" do
      let(:ability) { Ability.new(nil) }

      it "can view full history" do
        expect(ability).to be_able_to(:view_full_history, :asset)
      end

      it "can compare chart" do
        expect(ability).to be_able_to(:compare_chart, :asset)
      end

      it "can select currency" do
        expect(ability).to be_able_to(:select_currency, :asset)
      end

      it "can compare simulation" do
        expect(ability).to be_able_to(:compare_simulation, :investment)
      end

      it "can view sma" do
        expect(ability).to be_able_to(:view_sma, :asset)
      end

      it "can select sma period" do
        expect(ability).to be_able_to(:select_sma_period, :asset)
      end
    end
  end

  describe "investment simulation permissions" do
    context "when user is logged in" do
      let(:user) { create(:user) }
      let(:ability) { Ability.new(user, simulation_count: 0) }

      it "can always simulate regardless of count" do
        expect(ability).to be_able_to(:simulate, :investment)
      end

      context "when count is at limit" do
        it "can still simulate" do
          ability_at_limit = Ability.new(user, simulation_count: 5)
          expect(ability_at_limit).to be_able_to(:simulate, :investment)
        end
      end

      context "when count exceeds limit" do
        it "can still simulate" do
          ability_over_limit = Ability.new(user, simulation_count: 10)
          expect(ability_over_limit).to be_able_to(:simulate, :investment)
        end
      end
    end

    context "when user is anonymous (guest)" do
      let(:ability) { Ability.new(nil, simulation_count: 0) }

      context "when count is 0" do
        it "can simulate" do
          expect(ability).to be_able_to(:simulate, :investment)
        end
      end

      context "when count is less than 5" do
        it "can simulate" do
          ability_under_limit = Ability.new(nil, simulation_count: 4)
          expect(ability_under_limit).to be_able_to(:simulate, :investment)
        end
      end

      context "when count is 5" do
        it "cannot simulate" do
          ability_at_limit = Ability.new(nil, simulation_count: 5)
          expect(ability_at_limit).not_to be_able_to(:simulate, :investment)
        end
      end

      context "when count exceeds 5" do
        it "cannot simulate" do
          ability_over_limit = Ability.new(nil, simulation_count: 10)
          expect(ability_over_limit).not_to be_able_to(:simulate, :investment)
        end
      end
    end

    context "edge cases" do
      it "handles nil simulation_count as 0" do
        ability = Ability.new(nil, simulation_count: nil)
        expect(ability).to be_able_to(:simulate, :investment)
      end

      it "handles missing simulation_count option" do
        ability = Ability.new(nil, {})
        expect(ability).to be_able_to(:simulate, :investment)
      end
    end
  end
end
