# frozen_string_literal: true

module Arena
  # Asks the model that played a monthly round for its own words, at most twice a run, and publishes them only if
  # Arena::LetterCheck refuses nothing (docs/adr/0054-what-decided-a-round.md).
  class LetterService
    include Callable
    include AnthropicClient

    class ReplyError < StandardError; end
    class AccountUnavailableError < StandardError; end

    MAX_REPLIES = 2
    # Across every run: an outage's retries included, a letter is never asked for more often.
    MAX_REQUESTS = 6
    MAX_TOKENS = 16_000
    EFFORT = :medium
    TIMEOUT_SECONDS = 120
    MAX_RETRIES = 1

    def self.passing?(error)
      case error
      when Anthropic::Errors::APIConnectionError then true
      when Anthropic::Errors::APIStatusError then error.status.in?([408, 429]) || error.status >= 500
      else false
      end
    end

    def initialize(round:, purchases:, client: nil)
      @round = round
      @purchases = purchases
      @client = client
    end

    # Nil when the round's letter is written, refused, or being written by another run: none is paid for twice.
    def call
      @letter = claim
      return if @letter.nil?

      write
      @letter
    end

    private

    def claim
      letter = Letter.find_by(arena_round_id: @round.id)
      return Letter.create!(round: @round, model:, status: "writing", facts:) if letter.nil?

      letter if letter.with_lock { letter.status_waiting? && letter.update!(status: "writing") }
    rescue ActiveRecord::RecordNotUnique
      nil
    end

    def facts = LetterFacts.new(@round, purchases: @purchases).to_h

    def write
      refused = []
      MAX_REPLIES.times do
        return fail_with("asked #{MAX_REQUESTS} times") if @letter.requests >= MAX_REQUESTS

        words = reply(ask(refused))
        refused = words ? LetterCheck.call(facts: @letter.facts, words:) : ["the reply broke the schema"]
        return publish(words) if refused.empty?
      end
      fail_with("refused: #{refused.join('; ')}")
    rescue StandardError => e
      failed(e)
    end

    def failed(error)
      message = "#{error.class}: #{error.message}"
      if AnthropicClient.account_failure?(error)
        @letter.billed? ? fail_with(message) : @letter.destroy!
        raise AccountUnavailableError, message
      end
      return wait(message) if !@letter.billed? && self.class.passing?(error)

      report(error)
      fail_with(message)
    end

    def ask(refused)
      @letter.update!(requests: @letter.requests + 1)
      message = request(LetterPrompt.new(facts: @letter.facts, refused: refused))
      @letter.update!(input_tokens: @letter.input_tokens + message.usage.input_tokens,
                      output_tokens: @letter.output_tokens + message.usage.output_tokens)
      message
    end

    def request(prompt)
      client.messages.create(
        model: model,
        max_tokens: MAX_TOKENS,
        system_: LetterPrompt::SYSTEM,
        messages: [{ role: "user", content: prompt.user_message }],
        output_config: { effort: EFFORT, format_: { type: :json_schema, schema: LetterPrompt::SCHEMA } },
        request_options: { timeout: TIMEOUT_SECONDS, max_retries: MAX_RETRIES }
      )
    end

    def publish(words) = @letter.update!(status: "published", **words.transform_values(&:strip))

    def reply(message)
      return if message.stop_reason == :schema_enforcement_failed
      raise ReplyError, "stopped with #{message.stop_reason}" unless message.stop_reason == :end_turn

      words = JSON.parse(message.content.rfind { |block| block.type == :text }&.text.to_s)
      return unless words.is_a?(Hash) && words.keys.sort == LetterPrompt::FIELDS.sort && words.values.all?(String)

      words
    end

    # Nothing was billed, and the outage will pass: a later daily run asks again (Arena::Letter.expired).
    def wait(message)
      Rails.logger.warn("Arena::LetterService round=#{@round.id} model=#{model} waits: #{message}")
      @letter.update!(status: "waiting", error_message: message.truncate(1000))
    end

    def fail_with(message)
      @letter.update!(status: "failed", error_message: message.truncate(1000))
    end

    def report(error)
      Rails.logger.error("Arena::LetterService round=#{@round.id} model=#{model} failed: #{error.message}")
      return unless Sentry.initialized?

      Sentry.capture_exception(error, extra: { round_id: @round.id, model: model, error_class: error.class.name })
    end

    def model = @model ||= @round.agent.decisions.models_of([@round])[@round] || @round.agent.strategy.model

    def client
      @client ||= default_anthropic_client
    end
  end
end
