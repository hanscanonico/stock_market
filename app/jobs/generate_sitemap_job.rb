# frozen_string_literal: true

require "builder"

class GenerateSitemapJob < ApplicationJob
  include UrlPathEncoding

  queue_as :maintenance

  SITE_URL = "https://vantage-ledger.com"

  def perform
    symbols = Asset.pluck(:symbol)
    tmp_path = Rails.public_path.join("sitemap.xml.tmp")
    begin
      tmp_path.write(build_sitemap(symbols))
      # Same filesystem, so the rename is atomic: crawlers never see a partial file.
      File.rename(tmp_path, Rails.public_path.join("sitemap.xml"))
    ensure
      FileUtils.rm_f(tmp_path)
    end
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
        url = "#{SITE_URL}/instruments/#{encode_path_segment(symbol)}"
        add_url(builder, url, priority: "0.6", changefreq: "weekly")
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
