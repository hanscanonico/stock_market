# frozen_string_literal: true

require "rails_helper"

RSpec.describe SeoHelper do
  def flat_translations(tree, prefix = nil)
    tree.flat_map do |key, value|
      path = [prefix, key].compact.join(".")
      value.is_a?(Hash) ? flat_translations(value, path) : [[path, value]]
    end
  end

  describe "translated titles" do
    I18n.available_locales.each do |locale|
      it "leaves the brand to the set_seo suffix in every #{locale} title key" do
        titles = flat_translations(I18n.t(".", locale: locale)).select { |key, _| key.match?(/[._]title\z/) }

        expect(titles.select { |_, text| text.to_s.include?(described_class::SITE_NAME) }).to be_empty
      end
    end
  end

  describe "#set_seo" do
    before do
      allow(helper.request).to receive_messages(original_url: "https://vantage-ledger.com/instruments?page=2", route_uri_pattern: "/screeners(.:format)")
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

    it "declares the Open Graph locale" do
      helper.set_seo(title: "My Page", description: "A description")

      expect(helper.content_for(:head)).to include('<meta property="og:locale" content="en_US">')
    end

    it "renders no hreflang alternates on a page without a French twin" do
      helper.set_seo(title: "My Page", description: "A description")

      expect(helper.content_for(:head)).not_to include("hreflang")
    end

    context "on a localized route" do
      before { allow(helper.request).to receive(:route_uri_pattern).and_return("/(:locale)(.:format)") }

      it "derives the hreflang cluster from the canonical" do
        helper.set_seo(title: "Home", description: "A description", canonical: "https://vantage-ledger.com/")

        head = helper.content_for(:head)
        expect(head).to include('<link rel="alternate" hreflang="en" href="https://vantage-ledger.com/">')
        expect(head).to include('<link rel="alternate" hreflang="fr" href="https://vantage-ledger.com/fr">')
        expect(head).to include('<link rel="alternate" hreflang="x-default" href="https://vantage-ledger.com/">')
        expect(head).to include('<meta property="og:locale:alternate" content="fr_FR">')
      end

      it "renders French alternates from a French canonical" do
        I18n.with_locale(:fr) do
          helper.set_seo(title: "Accueil", description: "Une description", canonical: "https://vantage-ledger.com/fr/alpha-arena")
        end

        head = helper.content_for(:head)
        expect(head).to include('<link rel="alternate" hreflang="en" href="https://vantage-ledger.com/alpha-arena">')
        expect(head).to include('<link rel="alternate" hreflang="fr" href="https://vantage-ledger.com/fr/alpha-arena">')
        expect(head).to include('<meta property="og:locale" content="fr_FR">')
        expect(head).to include('<meta property="og:locale:alternate" content="en_US">')
      end
    end

    context "with explicit alternates for twins on different slugs" do
      let(:alternates) do
        { "en" => "https://vantage-ledger.com/articles/rsi-indicator",
          "fr" => "https://vantage-ledger.com/fr/articles/indicateur-rsi",
          "x-default" => "https://vantage-ledger.com/articles/rsi-indicator" }
      end

      before do
        helper.set_seo(title: "RSI", description: "A description", alternates: alternates,
                       canonical: "https://vantage-ledger.com/articles/rsi-indicator")
      end

      it "uses them instead of deriving the cluster from the path" do
        expect(helper.content_for(:head))
          .to include('<link rel="alternate" hreflang="fr" href="https://vantage-ledger.com/fr/articles/indicateur-rsi">')
      end

      it "points the language switcher at the other language's twin" do
        expect(helper.content_for(:alternate_locale_path)).to eq("/fr/articles/indicateur-rsi")
      end
    end

    context "with article metadata" do
      before do
        helper.set_seo(title: "RSI", description: "A description",
                       article: { published_time: Date.new(2026, 3, 18), modified_time: Date.new(2026, 11, 4),
                                  section: "Technical analysis" })
      end

      it "marks the page as an article with its dates and section" do
        head = helper.content_for(:head)
        expect(head).to include('<meta property="og:type" content="article">',
                                '<meta property="article:published_time" content="2026-03-18">',
                                '<meta property="article:modified_time" content="2026-11-04">',
                                '<meta property="article:section" content="Technical analysis">')
      end
    end

    it "keeps og:type website for other pages" do
      helper.set_seo(title: "My Page", description: "A description")

      expect(helper.content_for(:head)).to include('<meta property="og:type" content="website">')
    end

    it "does not render noindex by default" do
      helper.set_seo(title: "My Page", description: "A description")

      head = helper.content_for(:head)
      expect(head).not_to include("noindex")
    end

    context "with a picture drawn for the page" do
      let(:picture) do
        instance_double(SharePictures::InstrumentPicture, path: "/share-pictures/instruments/NVDA.png?v=1.20261222", alt: "NVIDIA")
      end

      it "names it in place of the general card" do
        helper.set_seo(title: "My Page", description: "A description", share_picture: picture)

        expect(helper.content_for(:head)).to include(
          '<meta property="og:image" content="https://vantage-ledger.com/share-pictures/instruments/NVDA.png?v=1.20261222">',
          '<meta property="og:image:alt" content="NVIDIA">'
        )
      end

      it "gives way to a card made by hand" do
        helper.set_seo(title: "My Page", description: "A description", share_picture: picture, share_card: "arena")

        expect(helper.content_for(:head)).to include(%(<meta name="twitter:image" content="#{described_class.share_card_url('arena')}">))
      end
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

  describe "#heading_under" do
    subject(:heading) { Nokogiri::HTML5.fragment(helper.heading_under("← Markets in 2025", "/markets/2025", "The S&P 500 in May")) }

    let(:trail) { JSON.parse(heading.at_css("script").text)["itemListElement"] }

    it "writes the link to the page above, then the title", :aggregate_failures do
      expect(heading.at_css("a.back-link")["href"]).to eq("/markets/2025")
      expect(heading.at_css("a.back-link + h1").text).to eq("The S&P 500 in May")
    end

    it "gives search engines the same trail, without the arrow" do
      expect(trail.map { |step| step.values_at("position", "name", "item") }).to eq(
        [[1, "VantageLedger", "https://vantage-ledger.com/"], [2, "Markets in 2025", "https://vantage-ledger.com/markets/2025"],
         [3, "The S&P 500 in May", nil]]
      )
    end
  end
end
