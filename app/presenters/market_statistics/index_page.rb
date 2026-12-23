# frozen_string_literal: true

module MarketStatistics
  class IndexPage
    Section = Data.define(:key, :name, :pages)
    Page = Data.define(:name, :description, :path)

    def self.build = new

    def sections
      @sections ||= GROUPS.map do |key, pages|
        Section.new(key: key, name: I18n.t("market_statistics.groups.#{key}"),
                    pages: pages.map { |path, scope| page(path, scope) })
      end
    end

    def count = PAGES.size

    private

    def page(path, scope)
      Page.new(name: MarketStatistics.name_of(scope), description: MarketStatistics.description_of(scope),
               path: LocalizedPath.for(path, I18n.locale))
    end
  end
end
