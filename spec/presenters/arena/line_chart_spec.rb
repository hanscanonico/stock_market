# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::LineChart do
  { en: ["en-US", "Dec 1, 2026"], fr: ["fr-FR", "1er déc. 2026"] }.each do |language, (locale, day)|
    it "writes its figures and dates in the language of the page (#{language})", :aggregate_failures do
      I18n.with_locale(language) do
        expect(described_class.options(described_class::MONEY)).to include(locale: locale)
        expect(described_class.payload([Date.new(2026, 12, 1)], [])[:labels]).to eq([day])
      end
    end
  end
end
