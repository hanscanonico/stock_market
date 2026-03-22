# frozen_string_literal: true

require "rails_helper"

RSpec.describe WatchlistItem, type: :model do
  describe "associations" do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to belong_to(:asset).without_validating_presence }
  end

  describe "validations" do
    describe "asset_type inclusion" do
      it "is valid with a known asset type" do
        stock = create(:stock)
        item = build(:watchlist_item, asset: stock)
        expect(item).to be_valid
      end

      it "enforces asset_type via an inclusion validator" do
        validators = WatchlistItem.validators.map(&:class)
        expect(validators).to include(ActiveModel::Validations::InclusionValidator)
      end
    end

    describe "uniqueness" do
      it "prevents duplicate watchlist entries for the same user and asset" do
        user = create(:user)
        stock = create(:stock)
        create(:watchlist_item, user: user, asset: stock)

        duplicate = build(:watchlist_item, user: user, asset: stock)
        expect(duplicate).not_to be_valid
        expect(duplicate.errors[:asset_id]).to be_present
      end

      it "allows the same asset to be watched by different users" do
        stock = create(:stock)
        user1 = create(:user)
        user2 = create(:user)

        create(:watchlist_item, user: user1, asset: stock)
        item2 = build(:watchlist_item, user: user2, asset: stock)
        expect(item2).to be_valid
      end
    end
  end

end
