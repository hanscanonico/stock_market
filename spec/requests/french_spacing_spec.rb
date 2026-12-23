# frozen_string_literal: true

require "rails_helper"

RSpec.describe "French spacing" do
  {
    "/fr/articles" => %w[.articles-index-intro .articles-section-description .article-card-link .article-card-description],
    "/fr/articles/qu-est-ce-qu-un-etf" => %w[.article-title .article-dek .article-related-link .article-related-description],
    "/fr/instruments/%5EGSPC" => %w[.article-related-link .article-related-description]
  }.each do |path, places|
    it "keeps each sign and figure on its line at #{path}", :aggregate_failures do
      create(:index, symbol: "^GSPC", name: "S&P 500", currency: "USD", current_price: 7_000, current_price_date: Date.yesterday)
      get path

      places.each do |place|
        texts = response.parsed_body.css(place).map(&:text)
        expect(texts).to be_present, "nothing at #{place}"
        expect(texts.grep(FrenchSpacing::PLAIN_SPACES)).to be_empty, "a plain space at #{place}"
      end
    end
  end
end
