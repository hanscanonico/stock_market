# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pictures of shared links" do
  def meta(name) = response.parsed_body.at("meta[property='#{name}'], meta[name='#{name}']")["content"]

  {
    "/" => "site-en", "/fr" => "site-fr", "/alpha-arena" => "arena-en", "/fr/alpha-arena" => "arena-fr",
    "/stock-alerts" => "stock_alerts-en", "/fr/when-stocks-fall" => "stock_falls-fr",
    "/overnight-returns" => "overnight_returns-en", "/fr/ai-assistants" => "ai_assistants-fr",
    "/investment_simulations?utm_source=x" => "simulator-en", "/investment_simulations?amount=100" => "site-en",
    "/articles/what-is-an-etf" => "site-en", "/articles/ai-trading-agents" => "arena-en", "/fr/articles/agents-ia-trading" => "arena-fr",
    "/golden-death-crosses" => "average_crosses-en", "/fr/stock-market-corrections" => "corrections-fr",
    "/record-highs" => "record_highs-en"
  }.each do |path, card|
    it "gives #{path} the picture #{card}, at the size it announces" do
      get path

      picture = Rails.public_path.join("share/#{card}.png").binread
      address = "https://vantage-ledger.com/share/#{card}.png?v=#{Digest::SHA256.hexdigest(picture).first(8)}"
      expect([meta("og:image"), meta("twitter:image")]).to all(eq(address))
      size = picture.byteslice(16, 8).unpack("N2")
      expect([meta("og:image:width"), meta("og:image:height")].map(&:to_i)).to eq(size)
      expect(meta("og:image:alt")).to be_present
    end
  end

  it "has a picture and a description in every locale for each page that names its own" do
    named = Rails.root.glob("app/{views,presenters}/**/*.{erb,rb}").flat_map { it.read.scan(/share_card(?:: | = \()"(\w+)"/) }.flatten.uniq
    missing = named.product(I18n.available_locales).reject do |card, locale|
      Rails.public_path.join("share/#{card}-#{locale}.png").exist? && I18n.exists?("seo.share_cards.#{card}", locale, fallback: false)
    end

    expect(named).to include("simulator", "super_bowl")
    expect(missing).to be_empty
  end

  it "names the same picture in a guide's structured data" do
    get "/articles/ai-trading-agents"

    schemas = response.parsed_body.css("script[type='application/ld+json']").map { |script| JSON.parse(script.text) }
    expect(schemas.find { |schema| schema["@type"] == "Article" }["image"]).to eq(meta("og:image"))
  end
end
