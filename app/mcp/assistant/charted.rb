# frozen_string_literal: true

module Assistant
  # A tool whose answer an assistant can show with a chart.
  module Charted
    extend ActiveSupport::Concern

    included { meta MCP::Apps.tool_meta(resource_uri: Chart::URI, legacy: true) }

    # An answer that can't be drawn is still an answer.
    def extras
      { Chart::KEY => @chart.to_h } if @chart&.line?
    rescue StandardError => e
      Server.report(e)
      nil
    end

    private

    def draw(source, **) = @chart = Chart.new(source, **)
  end
end
