# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetDescriptions::Prompt do
  let(:asset) { create(:crypto, symbol: "BTC-USD", name: "Bitcoin", currency: nil) }

  it "names the asset, its category and currency in the user message" do
    message = described_class.new(asset: asset, locale: :en).user_message

    expect(message).to include("Name: Bitcoin", "Symbol: BTC-USD", "Category: crypto", "Currency: USD")
  end

  it "asks for the language of the locale" do
    expect(described_class.new(asset: asset, locale: "fr").user_message).to include("Language: French")
  end

  it "keeps asset data out of the shared system prompt" do
    expect(described_class::SYSTEM).not_to include("Bitcoin")
  end
end
