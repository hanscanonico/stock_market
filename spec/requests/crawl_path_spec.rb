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

  describe "canonical and hreflang of a paged listing" do
    def head_href(selector)
      response.parsed_body.at_css(selector)&.[]("href")
    end

    it "points page 2 at itself" do
      get "/", params: { page: 2 }

      expect(head_href('link[rel="canonical"]')).to eq("https://vantage-ledger.com/?page=2")
    end

    it "points French page 2 at itself and cross-links the same page in both languages" do
      get "/fr", params: { page: 2 }

      expect(head_href('link[rel="canonical"]')).to eq("https://vantage-ledger.com/fr?page=2")
      expect(head_href('link[rel="alternate"][hreflang="en"]')).to eq("https://vantage-ledger.com/?page=2")
      expect(head_href('link[rel="alternate"][hreflang="fr"]')).to eq("https://vantage-ledger.com/fr?page=2")
      expect(head_href('link[rel="alternate"][hreflang="x-default"]')).to eq("https://vantage-ledger.com/?page=2")
    end

    it "consolidates the /instruments listing onto the home page's page 2" do
      get "/instruments", params: { page: 2 }

      expect(head_href('link[rel="canonical"]')).to eq("https://vantage-ledger.com/?page=2")
    end

    it "keeps the bare home URL as the canonical of page 1" do
      get "/", params: { page: 1 }

      expect(head_href('link[rel="canonical"]')).to eq("https://vantage-ledger.com/")
    end
  end
end
