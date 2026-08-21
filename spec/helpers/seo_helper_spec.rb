# frozen_string_literal: true

require "rails_helper"

RSpec.describe SeoHelper, type: :helper do
  describe "#set_seo" do
    before do
      allow(helper.request).to receive(:original_url).and_return("https://vantage-ledger.com/instruments?page=2")
    end

    it "sets the page title with site name suffix" do
      helper.set_seo(title: "My Page", description: "A description")

      expect(helper.content_for(:title)).to eq("My Page | VantageLedger")
    end

    it "renders meta description tag" do
      helper.set_seo(title: "My Page", description: "A description")

      head = helper.content_for(:head)
      expect(head).to include('name="description"')
      expect(head).to include('content="A description"')
    end

    it "renders canonical link stripping query params by default" do
      helper.set_seo(title: "My Page", description: "A description")

      head = helper.content_for(:head)
      expect(head).to include('rel="canonical"')
      expect(head).to include('href="https://vantage-ledger.com/instruments"')
    end

    context "with explicit canonical" do
      it "uses the provided canonical URL" do
        helper.set_seo(title: "My Page", description: "A description", canonical: "https://vantage-ledger.com/custom")

        head = helper.content_for(:head)
        expect(head).to include('href="https://vantage-ledger.com/custom"')
      end
    end

    context "with a relative canonical path" do
      it "promotes the canonical URL to an absolute one" do
        helper.set_seo(title: "My Page", description: "A description", canonical: "/screeners")

        head = helper.content_for(:head)
        expect(head).to include('href="https://vantage-ledger.com/screeners"')
      end
    end

    it "renders Open Graph tags" do
      helper.set_seo(title: "My Page", description: "A description")

      head = helper.content_for(:head)
      expect(head).to include('property="og:title"')
      expect(head).to include('property="og:description"')
      expect(head).to include('property="og:url"')
      expect(head).to include('property="og:type"')
      expect(head).to include('property="og:site_name"')
      expect(head).to include('property="og:image"')
    end

    it "renders Twitter Card tags" do
      helper.set_seo(title: "My Page", description: "A description")

      head = helper.content_for(:head)
      expect(head).to include('name="twitter:card"')
      expect(head).to include('name="twitter:title"')
      expect(head).to include('name="twitter:description"')
      expect(head).to include('name="twitter:image"')
    end

    it "does not render noindex by default" do
      helper.set_seo(title: "My Page", description: "A description")

      head = helper.content_for(:head)
      expect(head).not_to include("noindex")
    end

    context "with noindex: true" do
      it "renders the robots noindex meta tag" do
        helper.set_seo(title: "My Page", description: "A description", noindex: true)

        head = helper.content_for(:head)
        expect(head).to include('name="robots"')
        expect(head).to include('content="noindex"')
      end
    end
  end

  describe "#json_ld" do
    it "renders a JSON-LD script tag" do
      result = helper.json_ld({ "@context" => "https://schema.org", "@type" => "Organization", "name" => "Test" })

      expect(result).to include('type="application/ld+json"')
      expect(result).to include('"@type":"Organization"')
      expect(result).to include('"name":"Test"')
    end
  end
end
