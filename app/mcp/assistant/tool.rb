# frozen_string_literal: true

module Assistant
  # One thing an AI assistant can ask of the app: a subclass returns its data, or a sentence, from #answer.
  class Tool < MCP::Tool
    include Lookup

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

    def facts_of(assets)
      NewestPrices.of(assets).map do |live|
        AssetFacts.new(live, page: address_of(routes.instrument_path(symbol: live.asset.symbol)))
      end
    end

    def pricing_url = address_of(routes.new_subscription_path)

    def address_of(path) = "#{@site}#{LocalizedPath.for(path, I18n.locale)}"
    def routes = Rails.application.routes.url_helpers
  end
end
