# frozen_string_literal: true

require "rails_helper"

RSpec.describe GenerateSitemapJob, type: :job do
  describe "#perform" do
    let(:sitemap_path) { Rails.public_path.join("sitemap.xml") }

    before do
      create(:stock, symbol: "AAPL", name: "Apple Inc.")
      create(:stock, symbol: "MSFT", name: "Microsoft Corp.")
    end

    let(:tmp_path) { Rails.public_path.join("sitemap.xml.tmp") }

    after do
      sitemap_path.delete if sitemap_path.exist?
      FileUtils.rm_f(tmp_path)
    end

    it "queues the job correctly" do
      expect do
        described_class.perform_later
      end.to have_enqueued_job(described_class)
    end

    it "generates a sitemap.xml file" do
      described_class.perform_now

      expect(sitemap_path).to exist
    end

    it "includes static pages" do
      described_class.perform_now

      xml = sitemap_path.read
      expect(xml).to include("https://vantage-ledger.com/")
      expect(xml).to include("https://vantage-ledger.com/instruments")
      expect(xml).to include("https://vantage-ledger.com/investment_simulations")
    end

    it "includes asset URLs" do
      described_class.perform_now

      xml = sitemap_path.read
      expect(xml).to include("https://vantage-ledger.com/instruments/AAPL")
      expect(xml).to include("https://vantage-ledger.com/instruments/MSFT")
    end

    it "generates valid XML with urlset root" do
      described_class.perform_now

      xml = sitemap_path.read
      expect(xml).to include('xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"')
      expect(xml).to include("<urlset")
      expect(xml).to include("</urlset>")
    end

    it "does not leave a partial sitemap if building fails" do
      sitemap_path.write("<urlset>previous</urlset>")
      allow_any_instance_of(described_class).to receive(:build_sitemap).and_raise("boom")

      expect { described_class.perform_now }.to raise_error("boom")

      expect(sitemap_path.read).to eq("<urlset>previous</urlset>")
      expect(tmp_path).not_to exist
    end

    it "URL-encodes symbols with special characters" do
      create(:foreign_exchange, symbol: "USD/EUR", name: "US Dollar to Euro")

      described_class.perform_now

      xml = sitemap_path.read
      expect(xml).to include("USD%2FEUR")
    end
  end
end
