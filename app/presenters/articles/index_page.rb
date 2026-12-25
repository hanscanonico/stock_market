# frozen_string_literal: true

module Articles
  class IndexPage
    def self.build
      new
    end

    def sections
      @sections ||= by_category.map do |category, articles|
        Contents::Section.new(id: category.dasherize, name: I18n.t("articles.categories.#{category}.name"),
                              description: I18n.t("articles.categories.#{category}.description"),
                              entries: articles.map { |article| entry(article) })
      end
    end

    def article_count = Article.all.size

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

    def by_category
      Article.all.group_by(&:category).slice(*Article::CATEGORIES)
    end

    def entry(article)
      Contents::Entry.new(name: article.title, path: article.path, description: article.description,
                          length: I18n.t("articles.index.minutes", count: article.reading_minutes))
    end

    def list_items
      by_category.values.flatten.each_with_index.map do |article, index|
        { "@type" => "ListItem", "position" => index + 1, "url" => article.url, "name" => article.title }
      end
    end
  end
end
