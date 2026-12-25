# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::IndexPage do
  subject(:page) { described_class.build }

  it "lists the topics in editorial order, whatever the order of the articles" do
    allow(Article).to receive(:all).and_return(Article.all.reverse)

    expect(page.sections.map(&:id)).to eq(Article::CATEGORIES.map(&:dasherize))
  end

  it "places every article in exactly one section" do
    expect(page.sections.flat_map(&:entries).map(&:path)).to match_array(Article.all.map(&:path))
    expect(page.article_count).to eq(Article.all.size)
  end

  it "numbers every article in the collection's item list" do
    items = page.collection_schema.dig("mainEntity", "itemListElement")

    expect(items.pluck("position")).to eq((1..Article.all.size).to_a)
    expect(items.first["url"]).to eq("https://vantage-ledger.com/articles/how-to-invest-in-stocks")
  end
end
