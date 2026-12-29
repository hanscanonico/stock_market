# frozen_string_literal: true

require "rails_helper"

RSpec.describe SavedScreener do
  it_behaves_like "a threshold that fits its column", :saved_screener

  describe "validations" do
    it "is valid with a complete threshold-based condition" do
      expect(build(:saved_screener)).to be_valid
    end

    it "is valid with a series-based condition" do
      expect(build(:saved_screener, :series_comparison, comparator: "crosses_above")).to be_valid
    end

    it "requires a name" do
      expect(build(:saved_screener, name: "")).not_to be_valid
    end

    it "rejects a name over 80 characters" do
      expect(build(:saved_screener, name: "a" * 81)).not_to be_valid
    end

    it "rejects an unknown category" do
      expect(build(:saved_screener, category: "nonsense")).not_to be_valid
    end

    it "accepts every asset category and all" do
      (Asset::CATEGORIES + ["all"]).each do |category|
        expect(build(:saved_screener, category: category)).to be_valid
      end
    end

    it "rejects an indicator kind outside the registry" do
      screener = build(:saved_screener, indicator_kind: "not_an_indicator")
      expect(screener).not_to be_valid
      expect(screener.errors[:indicator_kind]).to be_present
    end

    it "rejects both threshold and comparison series" do
      screener = build(:saved_screener, :series_comparison, threshold: 30)
      expect(screener).not_to be_valid
      expect(screener.errors[:base]).to be_present
    end
  end

  describe "quota" do
    context "with a free user" do
      let(:user) { create(:user) }

      it "allows saving up to the free limit of screens" do
        create(:saved_screener, user: user)
        screener = build(:saved_screener, user: user)

        expect(screener).not_to be_valid
        expect(screener.errors[:base].sole).to start_with("The free plan has one saved search, and yours is in use.")
      end
    end

    context "with a pro user" do
      let(:user) { create(:user, :pro) }

      it "allows more than the free limit" do
        create(:saved_screener, user: user)
        expect(build(:saved_screener, user: user)).to be_valid
      end

      it "blocks the screen beyond what fair use allows" do
        stub_const("Entitlement::MOST_SAVED_SCREENERS", 3)
        create_list(:saved_screener, 3, user: user)
        screener = build(:saved_screener, user: user)

        expect(screener).not_to be_valid
        expect(screener.errors[:base].sole).to eq("You have 3 saved searches, as many as an account can have. Delete one to save another.")
      end
    end

    it "does not block updates of an existing screen at the limit" do
      screener = create(:saved_screener)
      expect(screener.update(name: "Renamed")).to be true
    end
  end

  describe "notify clamping" do
    it "clamps notify to false for a free user" do
      screener = create(:saved_screener, notify: true)
      expect(screener.notify).to be false
    end

    it "keeps notify true for a pro user" do
      screener = create(:saved_screener, user: create(:user, :pro), notify: true)
      expect(screener.notify).to be true
    end

    context "with a user who left Pro" do
      let(:screener) { create(:saved_screener, :notifying).tap { |saved| saved.user.update!(plan: "free") } }

      it "keeps the setting through a rename" do
        screener.update!(name: "Renamed")
        expect(screener.reload).to have_attributes(name: "Renamed", notify: true)
      end

      it "clamps it if switched off, then on again" do
        screener.update!(notify: false)
        screener.update!(notify: true)
        expect(screener.reload.notify).to be false
      end
    end
  end

  describe "#scan_fingerprint" do
    it "matches the presenter fingerprint for the same condition" do
      screener = create(:saved_screener, category: "stock")
      page = Screeners::IndexPage.build(
        params: { indicator_kind: "rsi", period: "14", output: "value",
                  comparator: "is_below", threshold: "30", category: "stock" },
        ability: Ability.new(screener.user)
      )

      expect(screener.scan_fingerprint).to eq(page.scan_fingerprint)
    end

    context "when the category differs" do
      it "differs" do
        stock = create(:saved_screener, category: "stock")
        all = create(:saved_screener, category: "all", user: create(:user))

        expect(stock.scan_fingerprint).not_to eq(all.scan_fingerprint)
      end
    end

    it "is shared across users for a category, never for a watchlist", :aggregate_failures do
      stocks, watchlists = %w[stock watchlist].map do |category|
        Array.new(2) { create(:saved_screener, user: create(:user), category: category).scan_fingerprint }
      end

      expect(stocks.uniq.size).to eq(1)
      expect(watchlists.uniq.size).to eq(2)
    end
  end
end
