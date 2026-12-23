# frozen_string_literal: true

module MarketStatisticsHelper
  def statistics_section?
    path = LocalizedPath.for(request.path, I18n.default_locale)
    ["/market-statistics", *MarketStatistics::PAGES.keys].any? { |page| "#{path}/".start_with?("#{page}/") }
  end
end
