# frozen_string_literal: true

module Assistant
  # What app/mcp/assistant/chart.html draws in the conversation, beside an answer:
  # docs/adr/0042-charts-in-the-conversation.md.
  class Chart
    URI = "ui://vantage-ledger/chart"
    KEY = "com.vantage-ledger/chart" # keep in sync with chart.html
    MOST_POINTS = 400 # a conversation has no room for more
    GREEN = "light-dark(%s, #3DA679)"
    # The site's colours, each with the one that stands for it in the dark. Its inks are those of the conversation.
    COLORS = {
      Arena::LineChart::AGENT_COLOR => GREEN % Arena::LineChart::AGENT_COLOR,
      "#0F7A4D" => GREEN % "#0F7A4D", "#3572C6" => "light-dark(#3572C6, #5E9BEF)",
      "#C27A12" => "light-dark(#C27A12, #C7821C)", "#9A4FA8" => "light-dark(#9A4FA8, #BF75CD)",
      Arena::LineChart::WINNER_COLOR => "var(--ink)", Arena::LineChart::BENCHMARK_COLOR => "var(--muted)"
    }.freeze

    VIEW = MCP::Apps.html_resource(uri: URI, name: "chart", title: "VantageLedger chart", prefers_border: true) do
      Rails.root.join("app/mcp/assistant/chart.html").read
    end

    # +source+ is a presenter whose page has a chart, at the address +page+. +about+ says more than the title.
    def initialize(source, title:, note:, page:, about: nil)
      @source = source
      @texts = { title: title, about: about, note: note }.compact
      @page = page
    end

    def to_h
      data = Arena::LineChart.thinned(@source.chart_data, most: MOST_POINTS)
      { days: data[:labels], lines: data[:datasets].map { |line| drawn(line) }, log: logarithmic?, locale: I18n.locale,
        by_day: I18n.t("assistant.chart.by_day"), link: link, **@texts }
    end

    private

    def logarithmic? = @source.chart_options.dig(:scales, :y, :type) == "logarithmic"

    def link = { label: I18n.t("assistant.chart.link"), url: @page }

    def drawn(line)
      { name: line[:label], values: line[:data].map { |value| value&.round }, color: COLORS.fetch(line[:borderColor]),
        width: line.fetch(:borderWidth, 2), dashes: line[:borderDash]&.join(" ") }.compact
    end
  end
end
