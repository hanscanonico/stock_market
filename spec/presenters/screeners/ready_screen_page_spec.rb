# frozen_string_literal: true

require "rails_helper"

RSpec.describe Screeners::ReadyScreenPage do
  let(:screen) { Screeners::ReadyScreen.find("oversold-stocks") }

  def page_with(count, limit: nil)
    matches = { "oversold-stocks" => Array.new(count) { |i| "match #{i}" } }
    result = Screeners::ReadyScreensService::Result.new(session_date: Date.new(2026, 12, 18), matches: matches)
    described_class.build(screen: screen, result: result, limit: limit)
  end

  it "keeps every match without a limit" do
    expect(page_with(6)).to have_attributes(total: 6, cut_short?: false, matches: have_attributes(size: 6))
  end

  it "keeps the total of a list it cuts" do
    expect(page_with(6, limit: 5)).to have_attributes(total: 6, cut_short?: true, matches: have_attributes(size: 5))
  end

  it "is whole at exactly the limit" do
    expect(page_with(5, limit: 5)).to have_attributes(total: 5, cut_short?: false)
  end

  it "leads to the other screens" do
    expect(page_with(0).other_screens.map(&:slug)).to eq(%w[overbought-stocks])
  end
end
