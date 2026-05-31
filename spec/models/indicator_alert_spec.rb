# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorAlert, type: :model do
  let(:user)  { create(:user) }
  let(:asset) { create(:stock) }

  def valid_attrs
    {
      user: user,
      asset: asset,
      indicator_kind: "rsi",
      period: 14,
      output: "value",
      comparator: "crosses_above",
      threshold: 70.0
    }
  end

  it "is valid with valid attrs" do
    expect(build(:indicator_alert, user: user, asset: asset)).to be_valid
  end

  describe "indicator_kind validation" do
    it "rejects non-alertable kinds" do
      alert = described_class.new(valid_attrs.merge(indicator_kind: "adx"))
      expect(alert).not_to be_valid
      expect(alert.errors[:indicator_kind]).to be_present
    end

    it "accepts alertable kinds" do
      alert = described_class.new(valid_attrs.merge(indicator_kind: "rsi"))
      alert.valid?
      expect(alert.errors[:indicator_kind]).to be_empty
    end
  end

  describe "output validation" do
    it "rejects invalid output for the kind" do
      alert = described_class.new(valid_attrs.merge(output: "bogus"))
      expect(alert).not_to be_valid
      expect(alert.errors[:output]).to be_present
    end
  end

  describe "right branch exclusivity" do
    it "is invalid with both threshold and compare_kind" do
      alert = described_class.new(
        valid_attrs.merge(threshold: 70.0, compare_kind: "sma", compare_period: 50, compare_output: "value")
      )
      expect(alert).not_to be_valid
      expect(alert.errors[:base]).to be_present
    end

    it "is invalid with neither threshold nor compare_kind" do
      alert = described_class.new(valid_attrs.merge(threshold: nil, compare_kind: nil))
      expect(alert).not_to be_valid
      expect(alert.errors[:base]).to be_present
    end
  end

  describe "free quota validation" do
    it "allows up to FREE_ALERT_LIMIT active alerts for free user" do
      alert = build(:indicator_alert, user: user, asset: asset)
      expect(alert).to be_valid
    end

    it "blocks a second active alert for free user" do
      create(:indicator_alert, user: user, asset: asset)
      alert = build(:indicator_alert, user: user, asset: asset)
      expect(alert).not_to be_valid
      expect(alert.errors[:base].to_s).to include("free plan")
    end

    it "allows unlimited alerts for pro user" do
      pro_user = create(:user, :pro)
      create(:indicator_alert, user: pro_user, asset: asset)
      alert = build(:indicator_alert, user: pro_user, asset: asset)
      expect(alert).to be_valid
    end
  end
end
