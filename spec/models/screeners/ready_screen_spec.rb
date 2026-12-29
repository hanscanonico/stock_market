# frozen_string_literal: true

require "rails_helper"

RSpec.describe Screeners::ReadyScreen do
  it "has valid criteria for every screen" do
    expect(described_class::ALL.map(&:criteria)).to all(be_valid)
  end

  it "holds past the levels that its title gives" do
    levels = described_class::ALL.select(&:threshold).to_h { |screen| [I18n.t("ready_screens.#{screen.key}.title"), screen.threshold] }

    expect(levels).to eq("Oversold stocks: RSI below 30" => 30, "Overbought stocks: RSI above 70" => 70)
  end

  it "is each the condition of a strategy we have tested" do
    expect(described_class::ALL.map { |screen| Arena::RuleTemplate.find(screen.strategy) }).to all(be_present)
  end
end
