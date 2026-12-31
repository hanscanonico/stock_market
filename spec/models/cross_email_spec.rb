# frozen_string_literal: true

require "rails_helper"

RSpec.describe CrossEmail do
  include ActiveSupport::Testing::TimeHelpers

  let(:index) { create(:index, symbol: "^GSPC") }

  it "keeps the address without spaces, in lower case" do
    expect(create(:cross_email, asset: index, email: "  Ann@Example.COM ").email).to eq("ann@example.com")
  end

  it "waits once per address and index, whatever the case", :aggregate_failures do
    create(:cross_email, asset: index, email: "ann@example.com")

    expect(build(:cross_email, asset: index, email: "ANN@example.com ")).not_to be_valid
    expect(build(:cross_email, asset: create(:index, symbol: "^NDX"), email: "ann@example.com")).to be_valid
  end

  it "refuses what isn't an address" do
    expect(build(:cross_email, asset: index, email: "ann at example")).not_to be_valid
  end

  it "refuses an address without a top-level domain", :aggregate_failures do
    expect(build(:cross_email, asset: index, email: "ann@localhost")).not_to be_valid
    expect(build(:cross_email, asset: index, email: "ann@example.c")).not_to be_valid
    expect(build(:cross_email, asset: index, email: "ann@example.co")).to be_valid
  end

  it "names the cross it awaits", :aggregate_failures do
    expect(build(:cross_email, golden: true).cross).to eq(:golden)
    expect(build(:cross_email, golden: false).cross).to eq(:death)
  end

  describe ".from_confirmation_token" do
    let(:cross_email) { create(:cross_email, asset: index) }

    before { freeze_time }

    it "finds the unconfirmed row of its token" do
      expect(described_class.from_confirmation_token(cross_email.confirmation_token)).to eq(cross_email)
    end

    it "still finds the row once it is confirmed, to say so" do
      token = cross_email.confirmation_token
      cross_email.update!(confirmed_at: Time.current)

      expect(described_class.from_confirmation_token(token)).to eq(cross_email)
    end

    it "keeps the token for its whole life, and no longer", :aggregate_failures do
      token = cross_email.confirmation_token

      travel(described_class::UNCONFIRMED_LIFE - 1.second) { expect(described_class.from_confirmation_token(token)).to eq(cross_email) }
      travel(described_class::UNCONFIRMED_LIFE + 1.second) { expect(described_class.from_confirmation_token(token)).to be_nil }
    end

    it "takes no stop token" do
      expect(described_class.from_confirmation_token(cross_email.stop_token)).to be_nil
    end
  end

  describe ".from_stop_token" do
    let(:cross_email) { create(:cross_email, :confirmed, asset: index) }

    it "finds the row of its token, confirmed or not", :aggregate_failures do
      unconfirmed = create(:cross_email, asset: index)

      expect(described_class.from_stop_token(cross_email.stop_token)).to eq(cross_email)
      expect(described_class.from_stop_token(unconfirmed.stop_token)).to eq(unconfirmed)
    end

    it "takes no confirmation token" do
      expect(described_class.from_stop_token(cross_email.confirmation_token)).to be_nil
    end

    it "keeps the token a year later" do
      token = cross_email.stop_token

      travel(1.year) { expect(described_class.from_stop_token(token)).to eq(cross_email) }
    end
  end
end
