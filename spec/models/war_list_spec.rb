# frozen_string_literal: true

require "rails_helper"

RSpec.describe WarList do
  it "holds wars and attacks named by lists, once each, with a source, a name in each language and their own date",
     :aggregate_failures do
    described_class::EVENTS.each do |event|
      expect(event.lists).to eq(event.lists.uniq), event.key
      expect((event.on - event.news_on).abs).to be <= 2, event.key
      expect(event.kind).to be_in(%w[war attack]), event.key
      expect(event.source).to start_with("https://"), event.key
      I18n.available_locales.each do |locale|
        expect(I18n.t("wars_and_attacks.events.#{event.key}", locale: locale, default: nil)).to be_present, "#{event.key} #{locale}"
      end
    end
    expect(described_class::EVENTS.map(&:key)).to eq(described_class::EVENTS.map(&:key).uniq)
  end

  it "counts lists built on the same data once", :aggregate_failures do
    event = described_class::EVENTS.first.with(lists: described_class::LISTS.values_at("lpl", "carson"))

    expect(event).not_to be_counted
    expect(event.with(lists: described_class::LISTS.values_at("lpl", "rbc"))).to be_counted
    expect(event.with(lists: described_class::LISTS.values_at("deutsche_bank", "first_citizens"))).not_to be_counted
  end

  it "reads each event's own date where it isn't New York's" do
    expect(described_class::EVENTS.find { it.key == "hamas" }).to have_attributes(on: Date.new(2023, 10, 7),
                                                                                  news_on: Date.new(2023, 10, 6))
  end

  it "leaves out the events that one set of data names" do
    expect(described_class.left_out.map(&:key)).to eq(%w[czechoslovakia hungary munich uss_cole afghanistan_2001 madrid london
                                                         libya_2011 syria_2014 abqaiq soleimani iran_israel_2024])
  end

  context "when the news came after it" do
    it "starts each clock before the news, or at the close of its day", :aggregate_failures do
      during = described_class::Event.new(key: "k", kind: "war", on: Date.new(2001, 9, 11), news_on: Date.new(2001, 9, 11),
                                          after_close: false, lists: [], source: "")
      after = during.with(after_close: true)

      expect([during.started_by?(Date.new(2001, 9, 10)), during.started_by?(Date.new(2001, 9, 11))]).to eq([true, false])
      expect([after.started_by?(Date.new(2001, 9, 11)), after.started_by?(Date.new(2001, 9, 12))]).to eq([true, false])
    end
  end
end
