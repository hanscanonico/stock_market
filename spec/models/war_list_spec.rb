# frozen_string_literal: true

require "rails_helper"

RSpec.describe WarList do
  it "holds only wars and attacks that at least two lists name, once each, with a source and a name in each language",
     :aggregate_failures do
    described_class::EVENTS.each do |event|
      expect(event.lists.uniq.size).to be >= described_class::FEWEST_LISTS, event.key
      expect(event.kind).to be_in(%w[war attack]), event.key
      expect(event.source).to start_with("https://"), event.key
      I18n.available_locales.each do |locale|
        expect(I18n.t("wars_and_attacks.events.#{event.key}", locale: locale, default: nil)).to be_present, "#{event.key} #{locale}"
      end
    end
    expect(described_class::EVENTS.map(&:key)).to eq(described_class::EVENTS.map(&:key).uniq)
  end

  context "when the news came after it" do
    it "starts each clock before the news, or at the close of its day", :aggregate_failures do
      during = described_class::Event.new(key: "k", kind: "war", news_on: Date.new(2001, 9, 11), after_close: false, lists: [], source: "")
      after = during.with(after_close: true)

      expect([during.started_by?(Date.new(2001, 9, 10)), during.started_by?(Date.new(2001, 9, 11))]).to eq([true, false])
      expect([after.started_by?(Date.new(2001, 9, 11)), after.started_by?(Date.new(2001, 9, 12))]).to eq([true, false])
    end
  end
end
