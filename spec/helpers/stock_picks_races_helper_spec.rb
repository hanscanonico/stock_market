# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockPicksRacesHelper do
  def list(**changes)
    StockPicksRaces::List.new(key: "pub_2027", publisher: "Pub", author: "Ann Writer", chosen_by: nil,
                              published_on: Date.new(2026, 12, 10), year: 2027, url: "https://example.com/picks",
                              reprinted_on: nil, paywalled: false, read_at: [], assumed: [], of_two: [],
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
    expect(source(assumed: ["GOOGL"])).to end_with("The article doesn't say which share class: we follow GOOGL.")
  end

  it "says the articles read name no share class" do
    expect(source(read_at: ["https://example.org/a"], paywalled: true, assumed: %w[GOOGL UHAL]))
      .to end_with("The articles we read don't say which share class: we follow GOOGL and UHAL.")
  end

  it "names the share class chosen where the article gives two" do
    expect(source(of_two: ["GOOGL"])).to end_with("It names two share classes of one company: we follow GOOGL.")
  end

  describe "#race_results_text" do
    def text(sessions, locale)
      page = instance_double(StockPicksRaces::ShowPage, headline: [], finished?: false, sessions: sessions,
                                                        as_of: Date.new(2027, 1, 4))
      I18n.with_locale(locale) { helper.race_results_text(page) }
    end

    it "counts the race's first session in the singular", :aggregate_failures do
      expect(text(1, :en)).to start_with("After 1 session, to the close of Jan 4, 2027")
      expect(text(1, :fr)).to start_with("Après 1 séance, à la clôture du 4 janvier 2027")
    end

    it "counts the sessions after it in the plural", :aggregate_failures do
      expect(text(2, :en)).to start_with("After 2 sessions, ")
      expect(text(2, :fr)).to start_with("Après 2 séances, ")
    end
  end

  describe "#race_late_note" do
    let(:page) { instance_double(StockPicksRaces::ShowPage, name_of: "Alcoa") }

    it "names the stocks counted at an older close and those still unpriced" do
      holdings = [StockPicksRaces::RaceService::Holding.new("AA", 1.0, 2.0, Date.new(2027, 1, 4)),
                  StockPicksRaces::RaceService::Holding.new("AA", 1.0, nil)]
      line = StockPicksRaces::RaceService::Line.new(key: "x", kind: :list, list: nil, holdings: holdings, points: [])

      expect(Nokogiri::HTML.fragment(helper.race_late_note(line, page)).text)
        .to eq("Counted at their last close: Alcoa (Jan 4, 2027). Waiting for a first close: Alcoa.")
    end
  end
end
