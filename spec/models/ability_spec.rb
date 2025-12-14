# frozen_string_literal: true

require "rails_helper"
require "cancan/matchers"

RSpec.describe Ability, type: :model do
  describe "investment simulation permissions" do
    context "when user is logged in" do
      let(:user) { create(:user) }
      let(:ability) { Ability.new(user, simulation_count: 0) }

      it "can always simulate regardless of count" do
        expect(ability).to be_able_to(:simulate, :investment)
      end

      it "can simulate even when count is at limit" do
        ability_at_limit = Ability.new(user, simulation_count: 5)
        expect(ability_at_limit).to be_able_to(:simulate, :investment)
      end

      it "can simulate even when count exceeds limit" do
        ability_over_limit = Ability.new(user, simulation_count: 10)
        expect(ability_over_limit).to be_able_to(:simulate, :investment)
      end
    end

    context "when user is anonymous (guest)" do
      let(:ability) { Ability.new(nil, simulation_count: 0) }

      it "can simulate when count is 0" do
        expect(ability).to be_able_to(:simulate, :investment)
      end

      it "can simulate when count is less than 5" do
        ability_under_limit = Ability.new(nil, simulation_count: 4)
        expect(ability_under_limit).to be_able_to(:simulate, :investment)
      end

      it "cannot simulate when count is 5" do
        ability_at_limit = Ability.new(nil, simulation_count: 5)
        expect(ability_at_limit).not_to be_able_to(:simulate, :investment)
      end

      it "cannot simulate when count exceeds 5" do
        ability_over_limit = Ability.new(nil, simulation_count: 10)
        expect(ability_over_limit).not_to be_able_to(:simulate, :investment)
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
