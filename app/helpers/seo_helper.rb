# frozen_string_literal: true

module SeoHelper
  include LocaleHelper

  SITE_NAME = "VantageLedger"
  SITE_URL = "https://vantage-ledger.com"
  DEFAULT_OG_IMAGE = "/icon.png"

  def set_seo(title:, description:, canonical: nil, noindex: false)
    full_title = "#{title} | #{SITE_NAME}"
    content_for(:title, full_title)

    canonical_url = absolute_canonical(canonical)

    content_for(:head) do
      tags = seo_meta_tags(full_title, description, canonical_url)
      tags.concat(locale_alternate_tags(canonical_url)) if localized_route?
      tags << tag.meta(name: "robots", content: "noindex") if noindex
      safe_join(tags, "\n")
    end
  end

  def json_ld(data)
    json = ActiveSupport::SafeBuffer.new(data.to_json)
    content_tag(:script, json, type: "application/ld+json")
  end

  private

  def absolute_canonical(canonical)
    return request.original_url.split("?").first if canonical.blank?

    URI.join(SITE_URL, canonical).to_s
  end

  def locale_alternate_tags(canonical_url)
    path = URI(canonical_url).path
    hrefs = I18n.available_locales.index_with { |locale| URI.join(canonical_url, LocalizedPath.for(path, locale)).to_s }
    [
      *hrefs.map { |locale, href| tag.link(rel: "alternate", hreflang: locale, href: href) },
      tag.link(rel: "alternate", hreflang: "x-default", href: hrefs.fetch(I18n.default_locale)),
      tag.meta(property: "og:locale:alternate", content: OG_LOCALES.fetch(alternate_locale))
    ]
  end

  def seo_meta_tags(full_title, description, canonical_url)
    og_image_url = "#{SITE_URL}#{DEFAULT_OG_IMAGE}"

    [
      tag.meta(name: "description", content: description),
      tag.link(rel: "canonical", href: canonical_url),
      tag.meta(property: "og:title", content: full_title),
      tag.meta(property: "og:description", content: description),
      tag.meta(property: "og:url", content: canonical_url),
      tag.meta(property: "og:type", content: "website"),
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
