# frozen_string_literal: true

require "builder"

class GenerateSitemapJob < ApplicationJob
  queue_as :default

  SITE_URL = "https://vantage-ledger.com"

  def perform
    symbols = Assets::All.pluck(:symbol)
    xml = build_sitemap(symbols)
    Rails.public_path.join("sitemap.xml").write(xml)
    Rails.logger.info("Sitemap generated with #{symbols.size} asset URLs")
  end

  private

  def build_sitemap(symbols)
    builder = Builder::XmlMarkup.new(indent: 2)
    builder.instruct!(:xml, version: "1.0", encoding: "UTF-8")
    builder.urlset(xmlns: "http://www.sitemaps.org/schemas/sitemap/0.9") do
      add_url(builder, "#{SITE_URL}/", priority: "1.0", changefreq: "daily")
      add_url(builder, "#{SITE_URL}/instruments", priority: "0.8", changefreq: "daily")
      add_url(builder, "#{SITE_URL}/investment_simulations", priority: "0.7", changefreq: "weekly")
      add_url(builder, "#{SITE_URL}/articles", priority: "0.8", changefreq: "monthly")
      ArticlesController::ARTICLES.each do |article|
        add_url(builder, "#{SITE_URL}/articles/#{article[:slug]}", priority: "0.7", changefreq: "monthly")
      end

      symbols.each do |symbol|
        encoded_symbol = ERB::Util.url_encode(symbol)
        add_url(builder, "#{SITE_URL}/instruments/#{encoded_symbol}", priority: "0.6", changefreq: "weekly")
      end
    end
    builder.target!
  end

  def add_url(builder, loc, priority:, changefreq:)
    builder.url do
      builder.loc(loc)
      builder.lastmod(Date.current.iso8601)
      builder.changefreq(changefreq)
      builder.priority(priority)
    end
  end
end
