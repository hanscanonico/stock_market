# frozen_string_literal: true

require "rails_helper"

RSpec.describe UserChartPreference, type: :model do
  let(:user) { create(:user) }
  let(:stock) { create(:stock) }

  describe "associations" do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to belong_to(:asset).optional }
  end

  describe "validations" do
    it "is valid with empty enabled_indicators array" do
      pref = build(:user_chart_preference, user: user, enabled_indicators: [])
      expect(pref).to be_valid
    end

    it "is valid with a well-formed entry" do
      pref = build(:user_chart_preference, user: user, enabled_indicators: [
        { "kind" => "rsi", "position" => 0, "params" => { "periods" => [14] } }
      ])
      expect(pref).to be_valid
    end

    context "with kind not in the registry" do
      it "is invalid" do
        pref = build(:user_chart_preference, user: user, enabled_indicators: [
          { "kind" => "not_real", "position" => 0, "params" => {} }
        ])
        expect(pref).not_to be_valid
        expect(pref.errors[:enabled_indicators]).to be_present
      end
    end

    context "with position missing" do
      it "is invalid" do
        pref = build(:user_chart_preference, user: user, enabled_indicators: [
          { "kind" => "rsi", "params" => {} }
        ])
        expect(pref).not_to be_valid
      end
    end

    context "with enabled_indicators not an array" do
      it "is invalid" do
        pref = build(:user_chart_preference, user: user, enabled_indicators: { "bad" => "shape" })
        expect(pref).not_to be_valid
      end
    end
  end

  describe "unique index on (user_id, asset_id)" do
    it "enforces uniqueness per user per asset" do
      create(:user_chart_preference, user: user, asset: stock)
      duplicate = build(:user_chart_preference, user: user, asset: stock)
      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows one default (nil asset) and one per-asset preference" do
      create(:user_chart_preference, user: user, asset: nil)
      per_asset = build(:user_chart_preference, user: user, asset: stock)
      expect(per_asset).to be_valid
    end
  end
end
