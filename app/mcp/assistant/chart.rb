# frozen_string_literal: true

module Assistant
  # What app/mcp/assistant/chart.html draws in the conversation, beside an answer:
  # docs/adr/0042-charts-in-the-conversation.md.
  class Chart
    URI = "ui://vantage-ledger/chart"
    KEY = "com.vantage-ledger/chart" # keep in sync with chart.html
    MOST_POINTS = 400 # a conversation has no room for more

    VIEW = MCP::Apps.html_resource(uri: URI, name: "chart", title: "VantageLedger chart", prefers_border: true) do
      Rails.root.join("app/mcp/assistant/chart.html").read
    end

    # +source+ is a presenter whose page has a chart, at the address +page+. +about+ says more than the title.
    def initialize(source, title:, note:, page:, about: nil)
      @source = source
      @texts = { title: title, about: about, note: note }.compact
      @page = page
    end

    # A single day has no line.
    def line? = data[:labels].many?

    # Every line counts from the same stake, which is not its first amount: a purchase costs something on its day.
    def to_h
      { days: data[:labels], lines: data[:datasets].reject { |line| line[:hidden] }.map { |line| drawn(line) }, stake: Arena::Backtest::STAKE,
        format: format, log: logarithmic?, locale: I18n.locale, by_day: I18n.t("assistant.chart.by_day"),
        link: link, **@texts }
    end

    private

    def data = @data ||= Arena::LineChart.thinned(@source.chart_data, most: MOST_POINTS)

    def axis = @source.chart_options.dig(:scales, :y)

    def format = axis.dig(:ticks, :format)

    def logarithmic? = axis[:type] == "logarithmic"

    def link = { label: I18n.t("assistant.chart.link"), url: @page }

    def drawn(line)
      color = line[:borderColor]
      { name: line[:label], values: line[:data].map { |value| value&.round(format[:maximumFractionDigits]) },
        color: color, dark: Arena::LineChart::DARK_COLORS[color], width: line.fetch(:borderWidth, 2),
        dashes: line[:borderDash]&.join(" ") }.compact
    end
  end
end
