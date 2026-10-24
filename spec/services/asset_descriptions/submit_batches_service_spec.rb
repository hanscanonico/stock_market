# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetDescriptions::SubmitBatchesService do
  let(:batches_api) { instance_double(Anthropic::Resources::Messages::Batches) }
  let(:client) do
    instance_double(Anthropic::Client, messages: instance_double(Anthropic::Resources::Messages, batches: batches_api))
  end
  let(:submitted) { [] }

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let!(:crypto) { create(:crypto, symbol: "BTC-USD", name: "Bitcoin") }

  before do
    allow(batches_api).to receive(:create) do |requests:|
      submitted << requests
      Anthropic::Messages::MessageBatch.new(id: "msgbatch_#{submitted.size}", processing_status: :in_progress)
    end
  end

  def submitted_custom_ids
    submitted.flatten.pluck(:custom_id)
  end

  it "submits one request per asset and locale" do
    described_class.call(client: client)

    expect(submitted_custom_ids).to contain_exactly(
      "asset-#{stock.id}-en", "asset-#{stock.id}-fr", "asset-#{crypto.id}-en", "asset-#{crypto.id}-fr"
    )
  end

  it "keeps every custom_id within the API's format" do
    described_class.call(client: client)

    expect(submitted_custom_ids).to all(match(/\A[a-zA-Z0-9_-]{1,64}\z/))
  end

  it "sends the model, token budget, effort and prompts" do
    described_class.call(client: client, locales: ["fr"], categories: ["stock"])

    params = submitted.flatten.sole[:params]
    expect(params).to include(model: "claude-opus-5-5", max_tokens: 4000, output_config: { effort: :low },
                              system_: AssetDescriptions::Prompt::SYSTEM)
    expect(params[:messages].sole).to include(role: "user")
    expect(params[:messages].sole[:content]).to include("Apple Inc.", "AAPL", "French")
    expect(params.keys).not_to include(:thinking, :fallbacks)
  end

  it "records a batch with its request count" do
    batches = described_class.call(client: client)

    expect(batches.sole).to have_attributes(anthropic_batch_id: "msgbatch_1", status: "in_progress",
                                            request_count: 4, submitted_at: be_present)
    expect(batches.sole).to be_persisted
  end

  it "filters by category" do
    described_class.call(client: client, categories: ["crypto"])

    expect(submitted_custom_ids).to contain_exactly("asset-#{crypto.id}-en", "asset-#{crypto.id}-fr")
  end

  it "caps the number of requests at the limit" do
    described_class.call(client: client, limit: 3)

    expect(submitted_custom_ids.size).to eq(3)
  end

  it "splits requests over the batch size into several batches" do
    batches = described_class.call(client: client, batch_size: 3)

    expect(submitted.map(&:size)).to eq([3, 1])
    expect(batches.map(&:request_count)).to eq([3, 1])
  end

  context "with an existing description" do
    before { create(:asset_description, asset: stock, locale: "en") }

    it "skips the pairs already described" do
      described_class.call(client: client)

      expect(submitted_custom_ids).not_to include("asset-#{stock.id}-en")
      expect(submitted_custom_ids.size).to eq(3)
    end

    it "regenerates them with only_missing disabled" do
      described_class.call(client: client, only_missing: false)

      expect(submitted_custom_ids).to include("asset-#{stock.id}-en")
    end
  end

  it "records the custom_ids each batch carries" do
    batches = described_class.call(client: client, categories: ["stock"])

    expect(batches.sole.custom_ids).to contain_exactly("asset-#{stock.id}-en", "asset-#{stock.id}-fr")
  end

  context "with pairs awaiting import in an earlier batch" do
    before { create(:asset_description_batch, custom_ids: ["asset-#{stock.id}-en", "asset-#{crypto.id}-fr"]) }

    it "skips them" do
      described_class.call(client: client)

      expect(submitted_custom_ids).to contain_exactly("asset-#{stock.id}-fr", "asset-#{crypto.id}-en")
    end
  end

  context "with pairs from an already imported batch that failed" do
    before do
      create(:asset_description_batch, custom_ids: ["asset-#{stock.id}-en"], imported_at: Time.current)
    end

    it "submits them again" do
      described_class.call(client: client)

      expect(submitted_custom_ids).to include("asset-#{stock.id}-en")
    end
  end

  context "with nothing left to describe" do
    before do
      [stock, crypto].product(%w[en fr]).each { |asset, locale| create(:asset_description, asset:, locale:) }
    end

    it "submits no batch" do
      expect(described_class.call(client: client)).to be_empty
      expect(batches_api).not_to have_received(:create)
    end
  end

  it "rejects an unknown category" do
    expect { described_class.call(client: client, categories: ["shares"]) }.to raise_error(ArgumentError, /shares/)
  end

  it "rejects an unsupported locale" do
    expect { described_class.call(client: client, locales: ["de"]) }.to raise_error(ArgumentError, /de/)
  end

  context "without an API key" do
    around do |example|
      original = ENV.delete("ANTHROPIC_API_KEY")
      example.run
    ensure
      ENV["ANTHROPIC_API_KEY"] = original
    end

    it "fails with a clear error before submitting" do
      expect { described_class.call }.to raise_error(AnthropicClient::MissingApiKeyError, /ANTHROPIC_API_KEY/)
    end
  end
end
