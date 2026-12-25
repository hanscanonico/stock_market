# frozen_string_literal: true

module Arena
  # Runs outside the round lock and records a failed decision on an API or reply failure, which makes the strategy
  # hold the book; a key or account failure raises instead. See docs/adr/0005-claude-arena-decisions.md.
  class ClaudeDecisionService
    include Callable
    include AnthropicClient

    class ReplyError < StandardError; end
    class AccountUnavailableError < StandardError; end

    MAX_TOKENS = 16_000
    EFFORT = :medium # explicit and equal for every model; their defaults differ
    TIMEOUT_SECONDS = 120
    MAX_RETRIES = 1 # up to 18 sequential calls must not stall the daily run

    def initialize(agent:, as_of:, client: nil)
      @agent = agent
      @as_of = as_of
      @client = client
    end

    def call
      @agent.decisions.find_by(as_of: @as_of) || decide
    end

    private

    def decide
      brief = DecisionBriefService.call(agent: @agent, as_of: @as_of)
      attributes = { input_payload: brief.payload }
      message = ask(brief, attributes)
      message = ask(brief, attributes) if message.stop_reason == :schema_enforcement_failed # often right the next time
      persist(status: "succeeded", **attributes, **parse(message, brief))
    rescue AnthropicClient::MissingApiKeyError, Anthropic::Errors::APIError, ReplyError, JSON::ParserError => e
      raise AccountUnavailableError, "#{e.class}: #{e.message}" if AnthropicClient.account_failure?(e)

      report(e)
      persist(status: "failed", **attributes, error_message: "#{e.class}: #{e.message}".truncate(1000))
    end

    # Every reply is billed, one that is thrown away too.
    def ask(brief, attributes)
      request(brief).tap do |message|
        %i[input_tokens output_tokens].each do |kind|
          attributes[kind] = attributes[kind].to_i + message.usage.public_send(kind)
        end
      end
    end

    def request(brief)
      client.messages.create(
        model: model,
        max_tokens: MAX_TOKENS,
        system_: DecisionPrompt::SYSTEM,
        messages: [{ role: "user", content: DecisionPrompt.new(payload: brief.payload).user_message }],
        output_config: { effort: EFFORT, format_: { type: :json_schema, schema: DecisionPrompt::SCHEMA } },
        request_options: { timeout: TIMEOUT_SECONDS, max_retries: MAX_RETRIES }
      )
    end

    def parse(message, brief)
      raise ReplyError, "stopped with #{message.stop_reason}" unless message.stop_reason == :end_turn

      reply = JSON.parse(message.content.rfind { |block| block.type == :text }&.text.to_s)
      raise ReplyError, "reply does not match the schema" unless conforms?(reply)

      picks, dropped = validate_picks(reply["picks"], brief)
      raise ReplyError, "no valid picks (dropped #{dropped.pluck('symbol').join(', ')})" if picks.empty?

      { picks: picks, dropped_symbols: dropped,
        rationale: reply["rationale"].to_s.truncate(DecisionPrompt::MAX_RATIONALE_LENGTH) }
    end

    def conforms?(reply)
      reply.is_a?(Hash) && reply["picks"].is_a?(Array) && reply["rationale"].is_a?(String) &&
        reply["picks"].all?(Hash)
    end

    def validate_picks(raw_picks, brief)
      raw_picks.each_with_object([[], []]) do |raw, (picks, dropped)|
        symbol = raw["symbol"].to_s.strip
        asset = brief.assets_by_symbol[symbol]
        reason = drop_reason(asset, symbol, picks, brief.max_picks)
        next dropped << { "symbol" => symbol, "reason" => reason } if reason

        picks << { "symbol" => symbol, "asset_id" => asset.id,
                   "reason" => raw["reason"].to_s.truncate(DecisionPrompt::MAX_REASON_LENGTH) }
      end
    end

    def drop_reason(asset, symbol, picks, max_picks)
      if asset.nil? then "not_in_shortlist"
      elsif picks.any? { |pick| pick["symbol"] == symbol } then "duplicate"
      elsif picks.size >= max_picks then "over_limit"
      end
    end

    # The unique (agent, as_of) index settles a concurrent run: the first decision recorded wins.
    def persist(**attributes)
      @agent.decisions.create!(as_of: @as_of, model: model, **attributes)
    rescue ActiveRecord::RecordNotUnique
      @agent.decisions.find_by!(as_of: @as_of)
    end

    def report(error)
      Rails.logger.error("Arena::ClaudeDecisionService agent=#{@agent.slug} model=#{model} failed: #{error.message}")
      return unless Sentry.initialized?

      Sentry.capture_exception(error, extra: { agent_slug: @agent.slug, model: model, error_class: error.class.name,
                                               as_of: @as_of.to_s })
    end

    def model = @model ||= model_of_the_round || @agent.strategy.model

    # A round keeps the model that opened it, or its result would be that of two.
    def model_of_the_round
      return if @agent.opens_round_on?(@as_of)

      round = @agent.current_round
      @agent.decisions.models_of([round])[round]
    end

    def client
      @client ||= default_anthropic_client
    end
  end
end
