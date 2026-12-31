# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::LetterPrompt do
  {
    "Sharp +15% 20-day recovery with a neutral RSI of 55 and still 7.6% below its 50-day average." =>
      "Sharp recovery with a neutral RSI and still below its average.",
    "Current holding with a sharp 5d rebound of +11.6% and a neutral RSI of 57, leaving room." =>
      "Current holding with a sharp rebound and a neutral RSI, leaving room.",
    "Broad strength (+23% over 60 days, +14% over 20 days) with an RSI of 65 that leaves room to run." =>
      "Broad strength, with an RSI that leaves room to run.",
    "Current holding with a solid 60d trend (+26%) and RSI 66; keeping it avoids turnover costs." =>
      "Current holding with a solid trend and RSI; keeping it avoids turnover costs."
  }.each do |reason, told|
    it "tells a stated reason without its numbers: #{told}" do
      expect(described_class.without_numbers(reason)).to eq(told)
    end
  end

  it "gives the model its purchases and reasons, and none of the site's figures", :aggregate_failures do
    message = described_class.new(facts: letter_facts).user_message

    expect(message).to include('"name": "Fortinet Inc."', '"outcome": "lost money"',
                               '"Sharp recovery with a neutral RSI and still below its average, leaving upside room."')
    expect(message).not_to match(/\d/)
  end

  it "says what was refused, to write it again" do
    message = described_class.new(facts: letter_facts, refused: ["mistakes_en: the future: 'll"]).user_message

    expect(message).to end_with("following every rule:\n- mistakes_en: the future: 'll")
  end
end
