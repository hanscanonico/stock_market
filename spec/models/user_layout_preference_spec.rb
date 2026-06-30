# frozen_string_literal: true

require "rails_helper"

RSpec.describe UserLayoutPreference do
  let(:user) { create(:user) }

  describe "#ordered_keys" do
    it "returns the canonical default order with no saved order" do
      preference = user.build_layout_preference

      expect(preference.ordered_keys).to eq(UserLayoutPreference::DEFAULT_BLOCK_ORDER)
    end

    it "keeps the saved order for known keys" do
      preference = user.build_layout_preference(block_order: %w[stats chart filter comparison returns])

      expect(preference.ordered_keys).to eq(%w[stats chart filter comparison returns])
    end

    it "appends new canonical keys missing from the saved order at the end" do
      preference = user.build_layout_preference(block_order: %w[chart returns])

      expect(preference.ordered_keys).to eq(%w[chart returns filter comparison stats])
    end

    it "drops unknown keys from the saved order" do
      preference = user.build_layout_preference(block_order: %w[chart legacy_block returns])

      expect(preference.ordered_keys).to eq(%w[chart returns filter comparison stats])
    end

    it "deduplicates repeated keys" do
      preference = user.build_layout_preference(block_order: %w[chart chart returns])

      expect(preference.ordered_keys).to eq(%w[chart returns filter comparison stats])
    end
  end

  describe "validations" do
    it "accepts an array of known keys" do
      preference = user.build_layout_preference(block_order: %w[chart returns])

      expect(preference).to be_valid
    end

    it "accepts an empty array" do
      preference = user.build_layout_preference(block_order: [])

      expect(preference).to be_valid
    end

    it "rejects unknown keys" do
      preference = user.build_layout_preference(block_order: %w[chart bogus])

      expect(preference).not_to be_valid
      expect(preference.errors[:block_order]).to be_present
    end
  end
end
