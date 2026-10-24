# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetDescription do
  subject(:description) { build(:asset_description) }

  it { is_expected.to be_valid }

  it "accepts every available locale" do
    I18n.available_locales.each do |locale|
      description.locale = locale.to_s
      expect(description).to be_valid
    end
  end

  it "rejects an unavailable locale" do
    description.locale = "de"
    expect(description).not_to be_valid
  end

  it "requires a body" do
    description.body = ""
    expect(description).not_to be_valid
  end

  it "allows a single description per asset and locale" do
    existing = create(:asset_description)
    duplicate = build(:asset_description, asset: existing.asset, locale: existing.locale)
    expect(duplicate).not_to be_valid
  end

  it "is destroyed with its asset" do
    description.save!
    expect { description.asset.destroy }.to change(described_class, :count).by(-1)
  end

  describe "Asset#description_for" do
    let(:asset) { create(:stock) }
    let!(:english) { create(:asset_description, asset: asset, locale: "en") }
    let!(:french) { create(:asset_description, asset: asset, locale: "fr") }

    it "returns the description in the requested locale" do
      expect(asset.description_for(:en)).to eq(english)
      expect(asset.description_for("fr")).to eq(french)
    end

    context "without a description in that locale" do
      before { french.destroy }

      it "returns nil" do
        expect(asset.description_for(:fr)).to be_nil
      end
    end
  end
end
