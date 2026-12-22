# frozen_string_literal: true

require "rails_helper"

RSpec.describe SearchEngines::AnnouncePagesService do
  let(:site) { "https://vantage-ledger.com" }
  let(:sent) { [] }

  before do
    allow(SearchEngines::IndexNowService).to receive(:call) { |urls:| sent.replace(urls) }
  end

  def sitemap(*entries)
    pages = entries.map do |path, changed_on, changefreq|
      "<url><loc>#{site}#{path}</loc>#{"<lastmod>#{changed_on}</lastmod>" if changed_on}" \
        "<changefreq>#{changefreq || 'daily'}</changefreq></url>"
    end
    xml = "<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">#{pages.join}</urlset>"
    allow(Sitemaps::DocumentService).to receive(:call).with(fresh: true).and_return(xml)
  end

  def announce = described_class.call

  it "starts with the pages that search engines are unlikely to know, and remembers them all", :aggregate_failures do
    sitemap(["/instruments/AAPL"], ["/fr/compare/AAPL-vs-MSFT"], ["/articles/rsi-indicator"], ["/record-highs"],
            ["/fr/alpha-arena/claude"])

    expect(announce).to eq(2)
    expect(sent).to eq(["#{site}/record-highs", "#{site}/fr/alpha-arena/claude"])
    expect(AnnouncedPage.count).to eq(5)
  end

  it "starts with the guides rewritten lately too, but not with a stock's latest price" do
    today = Date.current.iso8601
    sitemap(["/articles/new-guide", today, "monthly"], ["/articles/old-guide", 3.weeks.ago.to_date.iso8601, "monthly"],
            ["/instruments/AAPL", today, "weekly"])

    announce

    expect(sent).to eq(["#{site}/articles/new-guide"])
  end

  context "with pages already announced" do
    before do
      sitemap(["/movers", "2026-12-21"], ["/articles/rsi-indicator", "2026-11-04", "monthly"], ["/old"])
      announce
    end

    it "sends the new, the rewritten and the removed ones, but no daily price", :aggregate_failures do
      sitemap(["/movers", "2026-12-22"], ["/articles/rsi-indicator", "2026-12-22", "monthly"],
              ["/instruments/NEW", "2026-12-22", "weekly"])

      announce
      expect(sent).to eq(%w[/articles/rsi-indicator /instruments/NEW /old].map { |path| site + path })

      announce
      expect(sent).to be_empty
    end

    it "sends them again after a refusal" do
      sitemap(["/movers"], ["/new"])
      allow(SearchEngines::IndexNowService).to receive(:call).and_raise(SearchEngines::IndexNowService::SubmissionError)

      expect { announce }.to raise_error(SearchEngines::IndexNowService::SubmissionError)
      expect(AnnouncedPage.pluck(:url)).to contain_exactly("#{site}/movers", "#{site}/articles/rsi-indicator", "#{site}/old")
    end
  end

  it "reads the real sitemap, built afresh", :aggregate_failures do
    allow(Sitemaps::DocumentService).to receive(:call).and_call_original

    announce

    expect(sent).to include("#{site}/", "#{site}/fr/alpha-arena", "#{site}/about")
    expect(AnnouncedPage.find_by(url: "#{site}/articles/rsi-indicator").changed_on).to eq(Article.find("rsi-indicator").updated_on)
  end
end
