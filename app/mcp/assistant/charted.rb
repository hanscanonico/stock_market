# frozen_string_literal: true

module Assistant
  # A tool whose answer an assistant can show with a chart.
  module Charted
    extend ActiveSupport::Concern

    included { meta MCP::Apps.tool_meta(resource_uri: Chart::URI) }

    def extras = @chart && { Chart::KEY => @chart.to_h }

    private

    def draw(source, **) = @chart = Chart.new(source, **)
  end
end
