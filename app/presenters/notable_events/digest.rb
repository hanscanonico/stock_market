# frozen_string_literal: true

module NotableEvents
  # The events of one email, the rarest first, each with the page that covers it as a post would link it.
  class Digest
    include Rails.application.routes.url_helpers

    Story = Data.define(:event, :index, :url, :card_url) do
      delegate :kind, :variant, :facts, :occurred_on, to: :event
      def name = Asset.name_in_text(event.subject) || index&.name
    end

    PAGES = {
      "cross" => [AverageCrosses::IndexPage, :average_crosses_path, "average_crosses"],
      "correction" => [Corrections::IndexPage, :corrections_path, "corrections"],
      "bear_market" => [BearMarkets::IndexPage, :bear_markets_path, "site"],
      "record" => [RecordHighs::IndexPage, :record_highs_path, "record_highs"],
      "extreme_day" => [Extremes::IndexPage, :extremes_path, "extremes"],
      "streak" => [Streaks::IndexPage, :streaks_path, "site"]
    }.freeze

    def self.build(ids:) = new(NotableEvent.where(id: ids).rarest_first.to_a)

    def initialize(events)
      @events = events
      @pages = {}
    end

    def stories = @stories ||= @events.map { |event| story(event) }

    private

    def story(event)
      I18n.with_locale(:en) do
        case event.kind
        when "arena_round" then arena_story(event)
        when "period_end" then period_story(event)
        else index_story(event)
        end
      end
    end

    def index_story(event)
      page_class, path, card = PAGES.fetch(event.kind)
      page = @pages[page_class] ||= page_class.build(locale: :en)
      index = page.indexes.find { it.symbol == event.subject }
      Story.new(event: event, index: index, url: address(public_send(path)), card_url: card_url(card))
    end

    def arena_story(event)
      path = arena_result_path(horizon: event.facts.fetch("horizon"), ends_on: event.occurred_on)
      Story.new(event: event, index: nil, url: address(path), card_url: card_url("arena"))
    end

    def period_story(event)
      month = Date.strptime(event.subject, "%Y-%m")
      part = Period.part(month)
      path = case event.variant
             when "year" then market_path(month.year)
             when "quarter" then market_quarter_path(month.year, part)
             else market_month_path(month.year, part)
             end
      Story.new(event: event, index: nil, url: address(path), card_url: card_url("site"))
    end

    def address(path) = "#{SeoHelper::SITE_URL}#{path}"
    def card_url(card) = SeoHelper.share_card_url(card)
    def default_url_options = LocalizedPath.url_options
  end
end
