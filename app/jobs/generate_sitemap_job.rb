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
    builder.urlset(xmlns: "http://www.sitemaps.org/schemas/sitemap/0.9",
                   "xmlns:xhtml": "http://www.w3.org/1999/xhtml") do
      add_localized_urls(builder, "/", priority: "1.0", changefreq: "daily")
      add_localized_urls(builder, "/instruments", priority: "0.8", changefreq: "daily")
      add_url(builder, "#{SITE_URL}/investment_simulations", priority: "0.7", changefreq: "weekly")
      add_url(builder, "#{SITE_URL}/articles", priority: "0.8", changefreq: "monthly")
      ArticlesController::ARTICLES.each do |article|
        add_url(builder, "#{SITE_URL}/articles/#{article[:slug]}", priority: "0.7", changefreq: "monthly")
      end

      symbols.each do |symbol|
        add_localized_urls(builder, "/instruments/#{encode_path_segment(symbol)}", priority: "0.6",
                                                                                   changefreq: "weekly")
      end
    end
    builder.target!
  end

  def add_localized_urls(builder, path, priority:, changefreq:)
    alternates = I18n.available_locales.to_h { |locale| [locale.to_s, "#{SITE_URL}#{LocalizedPath.for(path, locale)}"] }
    alternates["x-default"] = alternates.fetch(I18n.default_locale.to_s)
    I18n.available_locales.each do |locale|
      add_url(builder, alternates.fetch(locale.to_s), priority:, changefreq:, alternates:)
    end
  end

  def add_url(builder, loc, priority:, changefreq:, alternates: {})
    builder.url do
      builder.loc(loc)
      alternates.each { |hreflang, href| builder.tag!("xhtml:link", rel: "alternate", hreflang:, href:) }
      builder.lastmod(Date.current.iso8601)
      builder.changefreq(changefreq)
      builder.priority(priority)
    end
  end
end
