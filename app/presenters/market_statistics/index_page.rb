# frozen_string_literal: true

module MarketStatistics
  class IndexPage
    def self.build = new

    def sections
      @sections ||= GROUPS.map do |key, pages|
        Contents::Section.new(id: key, name: I18n.t("market_statistics.groups.#{key}"), description: nil,
                              picture: Pictures.of(key),
                              entries: pages.map { |path, scope| entry(path, scope) })
      end
    end

    def count = PAGES.size

    private

    def entry(path, scope)
      Contents::Entry.new(name: MarketStatistics.name_of(scope), path: LocalizedPath.for(path, I18n.locale),
                          description: MarketStatistics.description_of(scope), length: nil)
    end
  end
end
