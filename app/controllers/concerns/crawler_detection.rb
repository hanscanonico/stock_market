# frozen_string_literal: true

# By the name they give: some send a browser's headers, and some run the scripts of a page.
module CrawlerDetection
  # Cubot is a brand of phones.
  CRAWLERS = /(?<!cu)bot|crawl|spider|google|preview|externalhit/i

  private

  def crawler? = request.user_agent.to_s.match?(CRAWLERS)
end
