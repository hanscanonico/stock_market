# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::LetterService do
  include_context "with a Claude monthly round"

  let(:messages_api) { instance_double(Anthropic::Resources::Messages) }
  let(:client) { instance_double(Anthropic::Client, messages: messages_api) }
  let(:sent) { [] }
  let(:words) do
    { reasons_en: "I bought Fortinet for firewall demand, and Generac for the storm season, as I said at the time.",
      reasons_fr: "J'ai acheté Fortinet pour la demande de pare-feu, et Generac pour la saison des tempêtes.",
      mistakes_en: "I was wrong about Generac: the storms never came, and I held it to the end.",
      mistakes_fr: "Je me suis trompé sur Generac\u00a0: les tempêtes ne sont pas venues, et je l'ai gardé." }
  end
  let(:overloaded) { anthropic_status_error(529, "overloaded_error", "Overloaded") }

  def reply(body, stop_reason: "end_turn")
    anthropic_message(body, model: "claude-opus-5-6", stop_reason:, usage: { input_tokens: 2000, output_tokens: 400 })
  end

  def stub_replies(*replies)
    allow(messages_api).to receive(:create) do |**params|
      sent << params
      answer = replies[sent.size - 1]
      answer.is_a?(Exception) ? raise(answer) : answer
    end
  end

  def write = described_class.call(round: round, purchases: purchases, client: client)

  it "publishes the words of the model that played the round, in both languages", :aggregate_failures do
    stub_replies(reply(words))

    letter = write

    expect(letter).to have_attributes(status: "published", model: "claude-opus-5-6", reasons_en: words[:reasons_en],
                                      mistakes_fr: words[:mistakes_fr], requests: 1, input_tokens: 2000,
                                      output_tokens: 400)
    expect(letter.facts.dig("figures", "return", "en")).to eq("+7.33%")
    expect(sent.sole).to include(model: "claude-opus-5-6", system_: Arena::LetterPrompt::SYSTEM)
    expect(sent.sole.dig(:output_config, :format_, :schema, :required)).to eq(Arena::LetterPrompt::FIELDS)
    expect(sent.sole[:messages].sole[:content]).to include('"Firewall demand."')
    expect(sent.sole[:messages].sole[:content]).not_to include("9,514")
  end

  it "asks again once, saying what was refused, and publishes the second words", :aggregate_failures do
    stub_replies(reply(words.merge(mistakes_en: "I'll trust rebounds less than I trusted Generac.")), reply(words))

    expect(write).to have_attributes(status: "published", requests: 2, input_tokens: 4000)
    expect(sent.last[:messages].sole[:content]).to include("- mistakes_en: the future: 'll")
  end

  it "keeps the month without Claude's words, refused twice", :aggregate_failures do
    refused = words.merge(reasons_fr: "J'ai acheté Fortinet après de bons résultats trimestriels, et Generac.")
    stub_replies(reply(refused), reply(refused))

    letter = write

    expect(letter).to have_attributes(status: "failed", requests: 2, reasons_en: nil)
    expect(letter.error_message).to eq("refused: reasons_fr: a cause its reasons don't give: résultats trimestriels")
  end

  it "counts a reply that broke the schema as one of its two" do
    stub_replies(reply({}, stop_reason: "schema_enforcement_failed"), reply(words))

    expect(write).to have_attributes(status: "published", requests: 2)
  end

  it "counts a reply without the four passages as broken" do
    stub_replies(reply(words.except(:mistakes_fr)), reply(words.except(:mistakes_fr)))

    expect(write).to have_attributes(status: "failed", error_message: "refused: the reply broke the schema")
  end

  it "records a refusal of the model as a failed letter" do
    stub_replies(reply({}, stop_reason: "refusal"))

    expect(write).to have_attributes(status: "failed", requests: 1, error_message: /stopped with refusal/)
  end

  %w[writing published failed].each do |status|
    it "never asks again for the letter of a round, #{status}", :aggregate_failures do
      create(:arena_letter, round: round, status: status)
      stub_replies

      expect(write).to be_nil
      expect(messages_api).not_to have_received(:create)
    end
  end

  {
    "an overloaded API" => -> { overloaded },
    "a rate limit" => -> { anthropic_status_error(429, "rate_limit_error", "Too many requests") },
    "a server error" => -> { anthropic_status_error(500, "api_error", "Internal error") },
    "a timeout" => -> { Anthropic::Errors::APITimeoutError.new(url: URI("https://api.anthropic.com"), request: nil) },
    "a lost connection" => -> { Anthropic::Errors::APIConnectionError.new(url: URI("https://api.anthropic.com"), request: nil) }
  }.each do |outage, error|
    it "lets the next daily run write the letter after #{outage} before any reply", :aggregate_failures do
      stub_replies(instance_exec(&error), reply(words))

      expect(write).to have_attributes(status: "waiting", requests: 1, input_tokens: 0, error_message: be_present)
      expect(Arena::Letter.due).to eq([round])
      expect(write).to have_attributes(status: "published", requests: 2)
    end
  end

  it "keeps the month without Claude's words after an outage that came once a reply was paid for" do
    stub_replies(reply(words.merge(mistakes_en: "I'll trust rebounds less than I trusted Generac.")), overloaded)

    expect(write).to have_attributes(status: "failed", requests: 2, input_tokens: 2000)
  end

  it "asks no more once a letter has had all its requests", :aggregate_failures do
    create(:arena_letter, round: round, status: "waiting", requests: described_class::MAX_REQUESTS)
    stub_replies

    expect(write).to have_attributes(status: "failed", error_message: "asked 6 times")
    expect(messages_api).not_to have_received(:create)
  end

  it "records a check that raised after a paid reply, rather than leaving the letter writing", :aggregate_failures do
    stub_replies(reply(words))
    allow(Arena::LetterCheck).to receive(:call).and_raise(NoMethodError, "boom")
    allow(Rails.logger).to receive(:error)

    expect(write).to have_attributes(status: "failed", error_message: "NoMethodError: boom", input_tokens: 2000)
    expect(Rails.logger).to have_received(:error).with(/LetterService round=#{round.id} .* failed: boom/)
  end

  it "lets a later run ask again, the account having refused the first request before any reply", :aggregate_failures do
    stub_replies(anthropic_status_error(400, "invalid_request_error", "Your credit balance is too low."))

    expect { write }.to raise_error(described_class::AccountUnavailableError, /credit balance/)
    expect(Arena::Letter.count).to eq(0)
  end
end
