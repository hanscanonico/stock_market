# frozen_string_literal: true

require "builder"

module Sitemaps
  class DocumentService
    include Callable

    CACHE_KEY = "sitemap/document"
    CACHE_TTL = 1.day
    SITE_URL = SeoHelper::SITE_URL

    def call
      Rails.cache.fetch(CACHE_KEY, expires_in: CACHE_TTL) { build }
    end

    private

    def build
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

        Asset.pluck(:symbol).each do |symbol|
          path = "/instruments/#{UrlPathEncoding.encode_path_segment(symbol)}"
          add_localized_urls(builder, path, priority: "0.6", changefreq: "weekly")
        end
      end
      builder.target!
    end

    def add_localized_urls(builder, path, priority:, changefreq:)
      alternates = LocalizedPath.alternates(path, SITE_URL)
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
end
