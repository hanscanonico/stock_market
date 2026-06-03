# frozen_string_literal: true

require "rails_helper"

RSpec.describe ScreenerUsage, type: :model do
  let(:user) { create(:user) }
  let(:fingerprint) { "abc123" }

  describe ".record!" do
    it "creates a new record" do
      expect { described_class.record!(user, fingerprint) }.to change(described_class, :count).by(1)
    end

    it "is idempotent — same fingerprint same day creates only 1 row" do
      described_class.record!(user, fingerprint)
      described_class.record!(user, fingerprint)
      expect(described_class.where(user:, scan_date: Date.current, fingerprint:).count).to eq(1)
    end
  end

  describe ".used_today" do
    context "with no scans today" do
      it "returns 0" do
        expect(described_class.used_today(user)).to eq(0)
      end
    end

    it "counts distinct scan rows for today" do
      create(:screener_usage, user:, scan_date: Date.current, fingerprint: "fp1")
      create(:screener_usage, user:, scan_date: Date.current, fingerprint: "fp2")
      expect(described_class.used_today(user)).to eq(2)
    end

    it "does not count yesterday's scans" do
      create(:screener_usage, user:, scan_date: Date.yesterday, fingerprint: "fp1")
      expect(described_class.used_today(user)).to eq(0)
    end
  end

  describe ".recorded?" do
    context "with no matching fingerprint today" do
      it "returns false" do
        expect(described_class.recorded?(user, fingerprint)).to be(false)
      end
    end

    it "returns true after recording" do
      described_class.record!(user, fingerprint)
      expect(described_class.recorded?(user, fingerprint)).to be(true)
    end
  end
end
