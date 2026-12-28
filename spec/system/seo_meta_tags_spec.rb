# frozen_string_literal: true

require "rails_helper"

RSpec.describe "SEO Meta Tags" do
  before do
    driven_by(:rack_test)
  end

  describe "homepage" do
    it "renders meta description" do
      visit instruments_path

      expect(page).to have_css('meta[name="description"]', visible: :all)
    end

    it "renders Open Graph tags" do
      visit instruments_path

      expect(page).to have_css('meta[property="og:title"]', visible: :all)
      expect(page).to have_css('meta[property="og:description"]', visible: :all)
      expect(page).to have_css('meta[property="og:url"]', visible: :all)
    end

    it "renders canonical link" do
      visit instruments_path

      expect(page).to have_css('link[rel="canonical"]', visible: :all)
    end

    it "renders Organization JSON-LD" do
      visit instruments_path

      json_ld_scripts = page.all('script[type="application/ld+json"]', visible: :all)
      json_ld_data = json_ld_scripts.map { |s| JSON.parse(s.text(:all)) }

      expect(json_ld_data).to include(hash_including("@type" => "Organization"))
    end

    it "renders WebSite JSON-LD with SearchAction" do
      visit instruments_path

      json_ld_scripts = page.all('script[type="application/ld+json"]', visible: :all)
      json_ld_data = json_ld_scripts.map { |s| JSON.parse(s.text(:all)) }

      website = json_ld_data.find { |d| d["@type"] == "WebSite" }
      expect(website).to be_present
      expect(website["potentialAction"]["@type"]).to eq("SearchAction")
    end
  end

  describe "asset show page" do
    let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

    before do
      create(:stock_value, asset: stock, date: Date.current, open: 150.0, close: 155.0)
    end

    it "renders asset-specific meta tags" do
      visit instrument_path(stock.symbol)

      expect(page).to have_title(/Apple Inc.*AAPL/)
      expect(page).to have_css('meta[name="description"]', visible: :all)
    end

    it "renders FinancialProduct JSON-LD" do
      visit instrument_path(stock.symbol)

      json_ld_scripts = page.all('script[type="application/ld+json"]', visible: :all)
      json_ld_data = json_ld_scripts.map { |s| JSON.parse(s.text(:all)) }

      expect(json_ld_data).to include(hash_including("@type" => "FinancialProduct"))
    end

    it "renders BreadcrumbList JSON-LD" do
      visit instrument_path(stock.symbol)

      json_ld_scripts = page.all('script[type="application/ld+json"]', visible: :all)
      json_ld_data = json_ld_scripts.map { |s| JSON.parse(s.text(:all)) }

      crumbs = json_ld_data.find { |schema| schema["@type"] == "BreadcrumbList" }.fetch("itemListElement")
      expect(crumbs.map { |crumb| crumb.values_at("@type", "position") }).to eq([1, 2, 3].map { |n| ["ListItem", n] })
      expect(crumbs.last["name"]).to include("(#{stock.symbol})")
    end

    it "starts the French breadcrumb with the site's name" do
      visit "/fr/instruments/#{stock.symbol}"

      json_ld_data = page.all('script[type="application/ld+json"]', visible: :all).map { |s| JSON.parse(s.text(:all)) }
      crumbs = json_ld_data.find { |schema| schema["@type"] == "BreadcrumbList" }.fetch("itemListElement")

      expect(crumbs.first(2).pluck("name")).to eq(%w[VantageLedger Marchés])
    end
  end

  describe "article show page" do
    it "renders Article JSON-LD" do
      visit article_path("how-to-invest-in-stocks")

      json_ld_scripts = page.all('script[type="application/ld+json"]', visible: :all)
      json_ld_data = json_ld_scripts.map { |s| JSON.parse(s.text(:all)) }

      expect(json_ld_data).to include(hash_including("@type" => "Article"))
    end
  end

  describe "investment simulations page" do
    it "renders meta tags" do
      visit investment_simulations_path

      expect(page).to have_title(/Dollar-Cost Averaging Calculator/)
      expect(page).to have_css('meta[name="description"]', visible: :all)
      expect(page).to have_css('link[rel="canonical"]', visible: :all)
    end
  end

  describe "screener page" do
    it "renders an absolute canonical link" do
      visit screeners_path

      canonical = page.find('link[rel="canonical"]', visible: :all)[:href]
      expect(canonical).to match(%r{\Ahttps?://[^/]+/screeners\z})
    end

    it "renders the site name once in the title" do
      visit screeners_path

      expect(page.title.scan("VantageLedger").size).to eq(1)
    end
  end

  describe "indicator alerts page" do
    it "renders the site name once in the title" do
      login_as(create(:user), scope: :user)
      visit indicator_alerts_path

      expect(page.title).to eq("My alerts | VantageLedger")
    end
  end

  describe "alpha arena page" do
    it "renders an absolute canonical link" do
      visit alpha_arena_path

      canonical = page.find('link[rel="canonical"]', visible: :all)[:href]
      expect(canonical).to match(%r{\Ahttps?://[^/]+/alpha-arena\z})
    end

    it "renders the site name once in the title" do
      visit alpha_arena_path

      expect(page.title.scan("VantageLedger").size).to eq(1)
    end
  end

  describe "alpha arena agent page" do
    let(:agent) { create(:arena_agent, name: "Momentum Agent", slug: "momentum-agent") }

    it "renders an absolute canonical link" do
      visit alpha_arena_agent_path(agent.slug)

      canonical = page.find('link[rel="canonical"]', visible: :all)[:href]
      expect(canonical).to match(%r{\Ahttps?://[^/]+/alpha-arena/momentum-agent\z})
    end

    it "renders the site name once in the title" do
      visit alpha_arena_agent_path(agent.slug)

      expect(page.title.scan("VantageLedger").size).to eq(1)
    end
  end
end
