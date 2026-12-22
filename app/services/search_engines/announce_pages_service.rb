# frozen_string_literal: true

module SearchEngines
  # Announces the sitemap's new, removed and rewritten pages. A daily price is no rewrite: IndexNow counts pages sent
  # again and again as spam, and crawlers already find those dates in the sitemap.
  class AnnouncePagesService
    include Callable

    Page = Data.define(:url, :changed_on, :changefreq) do
      def rewritten_since?(date)
        changefreq.in?(%w[monthly yearly]) && changed_on.present? && (date.nil? || changed_on > date)
      end
    end

    # In search engines long before the first announcement, and the protocol leaves such pages to the sitemap.
    ALREADY_FOUND = %r{\A#{Regexp.escape(SeoHelper::SITE_URL)}/(fr/)?(instruments|compare|articles)/}
    RECENT = 2.weeks

    def call
      announced = pages.select { |page| announce?(page) }
      removed = known.keys - pages.map(&:url)
      IndexNowService.call(urls: announced.map(&:url) + removed)
      remember(known.empty? ? pages : announced, removed)
      announced.size + removed.size
    end

    private

    def announce?(page)
      return !page.url.match?(ALREADY_FOUND) || page.rewritten_since?(RECENT.ago.to_date) if known.empty?

      !known.key?(page.url) || page.rewritten_since?(known[page.url])
    end

    def known
      @known ||= AnnouncedPage.pluck(:url, :changed_on).to_h
    end

    def pages
      @pages ||= sitemap_entries.map do |entry|
        Page.new(url: entry.at("loc").text, changed_on: entry.at("lastmod")&.text&.to_date,
                 changefreq: entry.at("changefreq").text)
      end
    end

    def sitemap_entries
      Nokogiri::XML(Sitemaps::DocumentService.call(fresh: true)).remove_namespaces!.xpath("//url")
    end

    def remember(announced, removed)
      AnnouncedPage.transaction do
        AnnouncedPage.where(url: removed).delete_all
        if announced.any?
          AnnouncedPage.upsert_all(announced.map { |page| page.to_h.slice(:url, :changed_on) }, unique_by: :url)
        end
      end
    end
  end
end
