# frozen_string_literal: true

require "rails_helper"

RSpec.describe WatchlistItem do
  describe "associations" do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to belong_to(:asset).without_validating_presence }
  end

  describe "validations" do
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

  describe ".watch" do
    let(:user) { create(:user) }
    let(:stock) { create(:stock) }

    context "with the same item inserted after the validation and before the insert" do
      before do
        create(:watchlist_item, user: user, asset: stock)
        uniqueness = described_class.validators_on(:asset_id).grep(ActiveRecord::Validations::UniquenessValidator).sole
        allow(uniqueness).to receive(:validate_each)
      end

      it "returns the inserted item as found", :aggregate_failures do
        item = user.watchlist_items.watch(stock)

        expect(item).to eq(user.watchlist_items.sole)
        expect(item.previously_new_record?).to be(false)
      end
    end

    it "raises the validation error of an invalid item" do
      expect { user.watchlist_items.watch(nil) }.to raise_error(ActiveRecord::RecordInvalid, /Asset must exist/)
    end
  end
end
