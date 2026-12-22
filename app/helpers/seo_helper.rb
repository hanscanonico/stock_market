# frozen_string_literal: true

module SeoHelper
  include LocaleHelper

  SITE_NAME = "VantageLedger"
  SITE_URL = "https://vantage-ledger.com"
  DEFAULT_OG_IMAGE = "/icon.png"

  # +alternates+ ({ hreflang => url }) is for pages whose twins differ by more than the /fr prefix, such as
  # articles with a slug per locale. +article+ ({ published_time:, modified_time:, section: }) marks an article.
  def set_seo(title:, description:, canonical: nil, noindex: false, alternates: nil, article: nil)
    full_title = "#{title} | #{SITE_NAME}"
    content_for(:title, full_title)

    canonical_url = absolute_canonical(canonical)
    provide(:alternate_locale_path, URI(alternates.fetch(alternate_locale.to_s)).path) if alternates

    content_for(:head) do
      tags = seo_meta_tags(full_title, description, canonical_url, og_type: article ? "article" : "website")
      tags.concat(article_meta_tags(**article)) if article
      tags.concat(locale_alternate_tags(canonical_url, alternates)) if alternates || localized_route?
      tags << tag.meta(name: "robots", content: "noindex") if noindex
      safe_join(tags, "\n")
    end
  end

  def json_ld(data)
    json = ActiveSupport::SafeBuffer.new(data.to_json)
    content_tag(:script, json, type: "application/ld+json")
  end

  # The page's parents as { name => url }, then its own name.
  def breadcrumb_json_ld(parents, current)
    items = [*parents.map { |name, url| { "name" => name, "item" => url } }, { "name" => current }]
    json_ld("@context" => "https://schema.org", "@type" => "BreadcrumbList",
            "itemListElement" => items.each.with_index(1).map do |item, position|
              { "@type" => "ListItem", "position" => position }.merge(item)
            end)
  end

  private

  def absolute_canonical(canonical)
    return request.original_url.split("?").first if canonical.blank?

    URI.join(SITE_URL, canonical).to_s
  end

  def locale_alternate_tags(canonical_url, alternates)
    uri = URI(canonical_url)
    query = "?#{uri.query}" if uri.query && alternates.nil?
    alternates ||= LocalizedPath.alternates(uri.path, canonical_url)
    [
      *alternates.map { |hreflang, href| tag.link(rel: "alternate", hreflang: hreflang, href: "#{href}#{query}") },
      tag.meta(property: "og:locale:alternate", content: OG_LOCALES.fetch(alternate_locale))
    ]
  end

  def article_meta_tags(published_time:, modified_time:, section:)
    [
      tag.meta(property: "article:published_time", content: published_time.iso8601),
      tag.meta(property: "article:modified_time", content: modified_time.iso8601),
      tag.meta(property: "article:section", content: section)
    ]
  end

  def seo_meta_tags(full_title, description, canonical_url, og_type:)
    og_image_url = "#{SITE_URL}#{DEFAULT_OG_IMAGE}"

    [
      tag.meta(name: "description", content: description),
      tag.link(rel: "canonical", href: canonical_url),
      tag.meta(property: "og:title", content: full_title),
      tag.meta(property: "og:description", content: description),
      tag.meta(property: "og:url", content: canonical_url),
      tag.meta(property: "og:type", content: og_type),
      tag.meta(property: "og:site_name", content: SITE_NAME),
      tag.meta(property: "og:locale", content: OG_LOCALES.fetch(I18n.locale)),
      tag.meta(property: "og:image", content: og_image_url),
      tag.meta(name: "twitter:card", content: "summary"),
      tag.meta(name: "twitter:title", content: full_title),
      tag.meta(name: "twitter:description", content: description),
      tag.meta(name: "twitter:image", content: og_image_url)
    ]
  end
end
