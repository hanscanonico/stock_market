# frozen_string_literal: true

module SeoHelper
  include LocaleHelper

  SITE_NAME = "VantageLedger"
  SITE_URL = "https://vantage-ledger.com"
  LOGO_PATH = "/icon.png?v=2" # browsers keep public files for a year: raise v to change it
  LOGO_URL = "#{SITE_URL}#{LOGO_PATH}".freeze
  DATASET_LICENSE_URL = "https://creativecommons.org/licenses/by/4.0/"

  # Caches keep a public file for a year by its address: a card redrawn needs another one.
  SHARE_CARD_PATHS = Rails.public_path.glob("share/*.png").to_h do |file|
    [file.basename(".png").to_s, "/share/#{file.basename}?v=#{Digest::SHA256.file(file).hexdigest.first(8)}"]
  end.freeze

  # Each card is 1200 by 630, with a picture for each locale.
  def self.share_card_url(card)
    "#{SITE_URL}#{SHARE_CARD_PATHS.fetch("#{card}-#{I18n.locale}")}"
  end

  def self.share_card?(card) = SHARE_CARD_PATHS.key?("#{card}-#{I18n.locale}")

  # For pages that search engines don't list. The others say more, through set_seo.
  def page_title(title)
    "#{title} | #{SITE_NAME}".tap { |full_title| content_for(:title, full_title) }
  end

  # +alternates+ ({ hreflang => url }) is for pages whose twins differ by more than the /fr prefix, such as articles
  # with a slug per locale. +article+ marks an article. A +share_card+ made by hand wins over a +share_picture+.
  def set_seo(title:, description:, canonical: nil, noindex: false, alternates: nil, article: nil, share_card: nil,
              share_card_alt: nil, share_picture: nil)
    full_title = page_title(title)

    canonical_url = absolute_canonical(canonical)
    provide(:alternate_locale_path, URI(alternates.fetch(alternate_locale.to_s)).path) if alternates

    content_for(:head) do
      tags = seo_meta_tags(full_title, description, canonical_url, og_type: article ? "article" : "website")
      tags.concat(picture_tags_for(share_card, share_card_alt, share_picture))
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

  # Describes a file of ours to Google Dataset Search. +coverage+ is the period, as two dates around a slash.
  def dataset_json_ld(name:, description:, url:, file_url:, coverage:, variables:)
    json_ld("@context" => "https://schema.org", "@type" => "Dataset",
            "name" => name, "description" => description, "url" => url,
            "creator" => { "@type" => "Organization", "name" => SITE_NAME, "url" => SITE_URL },
            "license" => DATASET_LICENSE_URL, "isAccessibleForFree" => true,
            "temporalCoverage" => coverage, "variableMeasured" => variables,
            "distribution" => [{ "@type" => "DataDownload", "encodingFormat" => "text/csv", "contentUrl" => file_url }])
  end

  # Search engines get the trail that the link and the heading show.
  def heading_under(back, path, title)
    parents = { SITE_NAME => root_path, back.delete_prefix("← ") => path }
    parents.transform_values! { |parent| URI.join(SITE_URL, parent) }
    safe_join([breadcrumb_json_ld(parents, title), link_to(back, path, class: "back-link"), tag.h1(title)], "\n")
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
    [
      tag.meta(name: "description", content: description),
      tag.link(rel: "canonical", href: canonical_url),
      tag.meta(property: "og:title", content: full_title),
      tag.meta(property: "og:description", content: description),
      tag.meta(property: "og:url", content: canonical_url),
      tag.meta(property: "og:type", content: og_type),
      tag.meta(property: "og:site_name", content: SITE_NAME),
      tag.meta(property: "og:locale", content: OG_LOCALES.fetch(I18n.locale)),
      tag.meta(name: "twitter:card", content: "summary_large_image"),
      tag.meta(name: "twitter:title", content: full_title),
      tag.meta(name: "twitter:description", content: description)
    ]
  end

  def section_share_card
    controller_path.split("/").first == "arena" ? "arena" : "site"
  end

  def picture_tags_for(share_card, share_card_alt, share_picture)
    return picture_tags("#{SITE_URL}#{share_picture.path}", share_picture.alt) if share_picture && !share_card

    card = share_card || section_share_card
    picture_tags(SeoHelper.share_card_url(card), share_card_alt || t("seo.share_cards.#{card}"))
  end

  def picture_tags(url, alt)
    [
      tag.meta(property: "og:image", content: url),
      tag.meta(property: "og:image:width", content: 1200),
      tag.meta(property: "og:image:height", content: 630),
      tag.meta(property: "og:image:alt", content: alt),
      tag.meta(name: "twitter:image", content: url)
    ]
  end
end
