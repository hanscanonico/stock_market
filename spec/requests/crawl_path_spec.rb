# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Crawl path to instruments" do
  let(:disallowed_patterns) do
    RobotsTxtController::RULES.readlines(chomp: true)
                              .filter_map { |line| line[/\ADisallow: (.+)/, 1] }
  end
  let!(:symbols) { Array.new(30) { |n| create(:stock, symbol: format("CRAWL%02d", n)).symbol } }

  before do
    host! "vantage-ledger.com"
    https!
  end

  def blocked_by_robots?(url)
    disallowed_patterns.any? { |pattern| url.match?(/\A#{Regexp.escape(pattern).gsub('\*', '.*')}/) }
  end

  def links_on_page
    response.parsed_body.css("a[href]").pluck("href")
  end

  def crawl_from(start, instrument_prefix)
    queue = [start]
    visited = Set.new
    found = Set.new

    while (url = queue.shift)
      next unless visited.add?(url)

      get url
      links = links_on_page.reject { |link| blocked_by_robots?(link) }
      found.merge(links.filter_map { |link| link[%r{\A#{instrument_prefix}/([^/?]+)\z}, 1] })
      queue.concat(links.grep(/\A#{Regexp.escape(start)}\?(.*&)?page=\d+/))
    end
    found
  end

  it "reaches every instrument from the English home page through unblocked links" do
    expect(crawl_from("/", "/instruments")).to include(*symbols)
  end

  it "reaches every instrument from the French home page through unblocked links" do
    expect(crawl_from("/fr", "/fr/instruments")).to include(*symbols)
  end

  it "lets crawlers read the price, linked from every page" do
    get "/"

    expect(links_on_page.reject { |link| blocked_by_robots?(link) }).to include("/pricing")
  end

  it "keeps the category filter on pager links without the blocked page size" do
    get "/instruments", params: { category: "stock" }

    expect(links_on_page).to include("/instruments?category=stock&page=2")
  end

  it "leaves the empty fields of the search out of pager links" do
    get "/instruments", params: { category: "stock", search: "", commit: "Search" }

    expect(links_on_page).to include("/instruments?category=stock&page=2")
  end

  it "leads back to the first page at its plain address", :aggregate_failures do
    get "/instruments", params: { category: "stock", page: 2 }

    expect(response.parsed_body.at_css(".pager [rel=prev]")["href"]).to eq("/instruments?category=stock")
    expect(response.parsed_body.at_css(".pager-numbers a")["href"]).to eq("/instruments?category=stock")
  end

  it "numbers the title of the pages after the first" do
    get "/fr/instruments", params: { category: "stock", page: 2 }

    expect(response.parsed_body.at_css("title").text).to eq("Cours des actions, page 2 | VantageLedger")
  end

  it "keeps a page size the visitor chose on pager links" do
    get "/", params: { items: 25 }

    expect(links_on_page).to include("/?items=25&page=2")
  end

  it "redirects a page past the end temporarily, since it can become valid as instruments grow" do
    get "/", params: { page: 99 }

    expect(response).to redirect_to("/instruments")
    expect(response).to have_http_status(:found)
  end

  it "keeps the filter and the rows per page on the redirect from a page past the end" do
    get "/instruments", params: { category: "stock", items: 50, page: 99 }

    expect(response).to redirect_to("/instruments?category=stock&items=50")
  end

  describe "canonical and hreflang of the lists" do
    def head_href(selector)
      response.parsed_body.at_css(selector)&.[]("href")
    end

    def canonical_of(address)
      get address
      head_href('link[rel="canonical"]')
    end

    it "points each list and its next pages at themselves", :aggregate_failures do
      %w[/instruments /instruments?page=2 /instruments?category=stock /instruments?category=stock&page=2
         /fr/instruments?category=stock /fr/instruments?category=stock&page=2].each do |address|
        expect(canonical_of(address)).to eq("https://vantage-ledger.com#{address}")
      end
    end

    it "cross-links the same page of a category in both languages", :aggregate_failures do
      get "/fr/instruments", params: { category: "stock", page: 2 }

      expect(head_href('link[hreflang="en"]')).to eq("https://vantage-ledger.com/instruments?category=stock&page=2")
      expect(head_href('link[hreflang="fr"]')).to eq("https://vantage-ledger.com/fr/instruments?category=stock&page=2")
      expect(head_href('link[hreflang="x-default"]')).to eq("https://vantage-ledger.com/instruments?category=stock&page=2")
    end

    it "keeps the bare address for the home page and leaves its next pages to the whole list", :aggregate_failures do
      expect(canonical_of("/?page=1")).to eq("https://vantage-ledger.com/")
      expect(canonical_of("/?page=2")).to eq("https://vantage-ledger.com/instruments?page=2")
      expect(canonical_of("/fr")).to eq("https://vantage-ledger.com/fr")
      expect(canonical_of("/fr?page=2")).to eq("https://vantage-ledger.com/fr/instruments?page=2")
    end

    it "points other ways into a category at the category", :aggregate_failures do
      category = "https://vantage-ledger.com/instruments?category=stock"

      expect(canonical_of("/instruments?category=all")).to eq("https://vantage-ledger.com/instruments")
      expect(canonical_of("/instruments?category=stock&items=25")).to eq(category)
      expect(canonical_of("/instruments?category=stock&sort=name&page=2")).to eq(category)
      expect(canonical_of("/instruments?category=stock&search=CRAWL")).to eq(category)
    end

    it "describes each category in its own words", :aggregate_failures do
      I18n.available_locales.each do |locale|
        texts = ["all", *Asset::CATEGORIES].map { |name| I18n.t("seo.instruments.descriptions.#{name}", locale: locale) }

        expect(texts.uniq.size).to eq(texts.size)
        expect(texts.map(&:length)).to all(be_between(100, 160))
      end
    end
  end
end
