# frozen_string_literal: true

module Articles
  class IndexPage
    Section = Data.define(:category, :name, :description, :articles)

    def self.build
      new
    end

    def sections
      @sections ||= Article::CATEGORIES.filter_map do |category|
        articles = Article.in_category(category)
        next if articles.empty?

        Section.new(category: category, name: I18n.t("articles.categories.#{category}.name"),
                    description: I18n.t("articles.categories.#{category}.description"), articles: articles)
      end
    end

    def article_count
      sections.sum { |section| section.articles.size }
    end

    def collection_schema
      {
        "@context" => "https://schema.org",
        "@type" => "CollectionPage",
        "name" => I18n.t("articles.index.heading"),
        "description" => I18n.t("articles.index.description"),
        "url" => URI.join(SeoHelper::SITE_URL, LocalizedPath.for("/articles", I18n.locale)).to_s,
        "inLanguage" => I18n.locale.to_s,
        "mainEntity" => { "@type" => "ItemList", "itemListElement" => list_items }
      }
    end

    private

    def list_items
      sections.flat_map(&:articles).each_with_index.map do |article, index|
        { "@type" => "ListItem", "position" => index + 1, "url" => article.url, "name" => article.title }
      end
    end
  end
end
