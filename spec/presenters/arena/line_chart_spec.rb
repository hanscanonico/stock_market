# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::LineChart do
  { en: "en-US", fr: "fr-FR" }.each do |language, locale|
    it "writes its figures in the language of the page (#{language})" do
      I18n.with_locale(language) { expect(described_class.options(described_class::MONEY)).to include(locale: locale) }
    end
  end

  it "gives the days as dates, which the browser writes" do
    expect(described_class.payload([Date.new(2026, 12, 1)], [])).to eq(labels: ["2026-12-01"], datasets: [])
  end
end
