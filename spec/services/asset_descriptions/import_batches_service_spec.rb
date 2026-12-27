# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetDescriptions::ImportBatchesService do
  let(:batches_api) { instance_double(Anthropic::Resources::Messages::Batches) }
  let(:client) do
    instance_double(Anthropic::Client, messages: instance_double(Anthropic::Resources::Messages, batches: batches_api))
  end

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let!(:crypto) { create(:crypto, symbol: "BTC-USD", name: "Bitcoin") }
  let!(:batch) { create(:asset_description_batch, anthropic_batch_id: "msgbatch_1", request_count: 4) }

  let(:results) do
    [
      succeeded("asset-#{stock.id}-fr", [{ type: "text", text: "Apple est une entreprise.\n\nSuite." }]),
      succeeded("asset-#{stock.id}-en", [{ type: "thinking", thinking: "plan", signature: "sig" },
                                         { type: "text", text: "  Apple is a company.\n\nMore.  " }]),
      response("asset-#{crypto.id}-en", { type: "errored",
                                          error: { type: "error", error: { type: "api_error", message: "x" } } }),
      succeeded("asset-#{crypto.id}-fr", [{ type: "text", text: "Je ne peux pas." }], stop_reason: "refusal")
    ]
  end

  def response(custom_id, result)
    Anthropic::Messages::MessageBatchIndividualResponse.new(custom_id: custom_id, result: result)
  end

  def succeeded(custom_id, content, stop_reason: "end_turn")
    response(custom_id, {
      type: "succeeded",
      message: { id: "msg_1", type: "message", role: "assistant", model: "claude-opus-5-5",
                 stop_reason: stop_reason, content: content,
                 usage: { input_tokens: 10, output_tokens: 20 } }
    })
  end

  def stub_status(status, **dates)
    allow(batches_api).to receive(:retrieve).with("msgbatch_1")
                                            .and_return(Anthropic::Messages::MessageBatch.new(id: "msgbatch_1",
                                                                                              processing_status: status,
                                                                                              **dates))
  end

  before { allow(batches_api).to receive(:results_streaming).with("msgbatch_1").and_return(results) }

  context "with an ended batch" do
    before { stub_status(:ended) }

    it "stores the text of each succeeded result under its asset and locale" do
      described_class.call(client: client)

      expect(stock.description_for(:en)).to have_attributes(body: "Apple is a company.\n\nMore.",
                                                            model: "claude-opus-5-5", generated_at: be_present)
      expect(stock.description_for(:fr).body).to eq("Apple est une entreprise.\n\nSuite.")
    end

    it "counts errored and refused results as failed and marks the batch imported" do
      described_class.call(client: client)

      expect(crypto.asset_descriptions).to be_empty
      expect(batch.reload).to have_attributes(status: "ended", succeeded_count: 2, failed_count: 2,
                                              imported_at: be_present)
    end

    it "returns the imported batches" do
      expect(described_class.call(client: client)).to eq([batch])
    end

    it "does not store a result truncated at max_tokens" do
      results.replace([succeeded("asset-#{stock.id}-en", [{ type: "text", text: "Cut" }], stop_reason: "max_tokens")])

      described_class.call(client: client)

      expect(stock.description_for(:en)).to be_nil
      expect(batch.reload.failed_count).to eq(1)
    end

    it "is idempotent on rerun" do
      described_class.call(client: client)

      expect { described_class.call(client: client) }.not_to change(AssetDescription, :count)
      expect(batches_api).to have_received(:retrieve).once
    end

    context "with an existing description" do
      before { create(:asset_description, asset: stock, locale: "en", body: "Old text") }

      it "replaces it" do
        described_class.call(client: client)

        expect(stock.description_for(:en).body).to eq("Apple is a company.\n\nMore.")
      end
    end

    context "with a result for a deleted asset" do
      before { results.replace([succeeded("asset-0-en", [{ type: "text", text: "Ghost" }])]) }

      it "counts it as failed" do
        described_class.call(client: client)

        expect(AssetDescription.count).to eq(0)
        expect(batch.reload.failed_count).to eq(1)
      end
    end
  end

  context "with a batch whose results Anthropic has deleted" do
    before { stub_status(:ended, archived_at: 3.weeks.ago) }

    it "closes it as failed without reading results, so that its descriptions can be asked for again" do
      described_class.call(client: client)

      expect(batch.reload).to have_attributes(succeeded_count: 0, failed_count: 4, imported_at: be_present)
      expect(batches_api).not_to have_received(:results_streaming)
    end
  end

  context "with a batch still in progress" do
    before { stub_status(:in_progress) }

    it "leaves it unimported without reading results" do
      expect(described_class.call(client: client)).to be_empty

      expect(batch.reload).to have_attributes(status: "in_progress", imported_at: nil)
      expect(batches_api).not_to have_received(:results_streaming)
    end
  end
end
