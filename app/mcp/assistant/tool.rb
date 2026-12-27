# frozen_string_literal: true

module Assistant
  # One thing an AI assistant can ask of the app: a subclass returns its data, or a sentence, from #answer.
  class Tool < MCP::Tool
    include Lookup
    include Refusals

    READS = { read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false }.freeze
    WRITES = { **READS, read_only_hint: false }.freeze

    class << self
      def call(server_context:, **arguments)
        tool = new(server_context[:user], site: server_context[:site])
        tool.spend_call
        respond(tool.answer(**arguments))
      rescue Refusal => e
        respond(e.message, error: e.error?)
      rescue StandardError => e
        Server.report(e)
        respond(I18n.t("assistant.failed"), error: true)
      end

      private

      # An argument that the tool doesn't have is refused before the call counts.
      def takes(properties = {}, required: [])
        input_schema(properties: properties, required: required, additionalProperties: false)
      end

      def respond(answer, error: false)
        MCP::Tool::Response.new([{ type: "text", text: answer.is_a?(String) ? answer : answer.to_json }], error: error)
      end
    end

    def initialize(user, site:)
      super()
      @user = user
      @site = site
    end

    def spend_call = CallAllowance.new(user, pricing_url: pricing_url).spend

    private

    attr_reader :user

    # Without +wait+, for an answer that isn't about the price.
    def facts_of(assets, wait: true)
      NewestPrices.of(assets, wait: wait).map do |live|
        AssetFacts.new(live, page: address_of(:instrument_path, symbol: live.asset.symbol))
      end
    end

    def note_beyond(most, total) = (I18n.t("assistant.only_first", count: most) if total > most)

    def helpers = ApplicationController.helpers
    def rounded(value) = value&.to_f&.round(2)

    def pricing_url = address_of(:new_subscription_path)

    def address_of(page, **)
      "#{@site}#{Rails.application.routes.url_helpers.public_send(page, **, **LocalizedPath.url_options)}"
    end
  end
end
