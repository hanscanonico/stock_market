# frozen_string_literal: true

module Articles
  class ShowPage
    SITE_URL = SeoHelper::SITE_URL
    LOGO_URL = "#{SITE_URL}#{SeoHelper::DEFAULT_OG_IMAGE}".freeze
    ORGANIZATION = { "@type" => "Organization", "name" => SeoHelper::SITE_NAME, "url" => SITE_URL }.freeze

    attr_reader :article

    delegate :title, :headline, :description, :category, :category_name, :published_on, :updated_on,
             :reading_minutes, :related, :alternate_urls, to: :article

    def self.build(article:)
      new(article: article)
    end

    def initialize(article:)
      @article = article
    end

    def canonical_url
      article.url
    end

    def seo_article_meta
      { published_time: published_on, modified_time: updated_on, section: category_name }
    end

    def date_label
      I18n.t(updated_on > published_on ? "articles.show.updated" : "articles.show.published")
    end

    def instruments
      @instruments ||= Asset.in_symbol_order(article.instrument_symbols)
    end

    # The result of the ready-made strategy this guide explains, once there is one.
    def tested_strategy
      return @tested_strategy if defined?(@tested_strategy)

      @tested_strategy = Arena::RuleTemplate.explained_by(article)&.example
    end

    def article_schema
      {
        "@context" => "https://schema.org",
        "@type" => "Article",
        "headline" => headline,
        "description" => description,
        "url" => canonical_url,
        "mainEntityOfPage" => { "@type" => "WebPage", "@id" => canonical_url },
        "datePublished" => published_on.iso8601,
        "dateModified" => updated_on.iso8601,
        "inLanguage" => I18n.locale.to_s,
        "articleSection" => category_name,
        "image" => LOGO_URL,
        "author" => ORGANIZATION,
        "publisher" => ORGANIZATION.merge("logo" => { "@type" => "ImageObject", "url" => LOGO_URL })
      }
    end

    def faq_schema(questions)
      {
        "@context" => "https://schema.org",
        "@type" => "FAQPage",
        "inLanguage" => I18n.locale.to_s,
        "mainEntity" => questions.map do |entry|
          { "@type" => "Question", "name" => entry.question,
            "acceptedAnswer" => { "@type" => "Answer", "text" => entry.answer } }
        end
      }
    end

    def breadcrumb_schema
      crumbs = [[SeoHelper::SITE_NAME, LocalizedPath.for("/", I18n.locale)],
                [I18n.t("articles.index.heading"), LocalizedPath.for("/articles", I18n.locale)],
                [headline, article.path]]
      {
        "@context" => "https://schema.org",
        "@type" => "BreadcrumbList",
        "itemListElement" => crumbs.each_with_index.map do |(name, path), index|
          { "@type" => "ListItem", "position" => index + 1, "name" => name, "item" => URI.join(SITE_URL, path).to_s }
        end
      }
    end
  end
end
