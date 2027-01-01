# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockPicksRacesHelper do
  def list(**changes)
    StockPicksRaces::List.new(key: "pub_2027", publisher: "Pub", author: "Ann Writer", chosen_by: nil,
                              published_on: Date.new(2026, 12, 10), year: 2027, url: "https://example.com/picks",
                              reprinted_on: nil, paywalled: false, read_at: [], assumed: [],
                              weights: { "GOOGL" => 1.to_d }, **changes)
  end

  def source(**changes) = Nokogiri::HTML.fragment(helper.race_list_source(list(**changes))).text

  it "links to the article itself" do
    expect(source).to eq("Published on Dec 10, 2026 by Ann Writer, Pub. The article.")
  end

  it "says where a reprinted article was read" do
    expect(source(reprinted_on: "Longbridge")).to end_with("The article, reprinted on Longbridge.")
  end

  it "says where a paywalled article's names were read" do
    expect(source(paywalled: true, read_at: ["https://www.example.org/a"]))
      .to end_with("The article. The article is for subscribers: we read its names in example.org.")
  end

  it "names the share class chosen where the article gives none" do
    expect(source(assumed: ["GOOGL"])).to end_with("Where it names no share class, we follow GOOGL.")
  end
end
