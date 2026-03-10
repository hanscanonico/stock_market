# frozen_string_literal: true

require "rails_helper"

RSpec.describe SingleAssetImportJob, type: :job do
  it "retries at most 2 times" do
    expect(described_class.sidekiq_options_hash["retry"]).to eq(2)
  end

  describe "#perform" do
    let(:symbol) { "AAPL" }
    let(:name) { "Apple Inc." }
    let(:category) { "stock" }

    before do
      allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
      allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
    end

    context "when SingleSync succeeds" do
      let(:asset) { create(:stock, symbol: symbol, name: name, last_synced_at: Time.current) }

      before do
        allow(Assets::SingleSync).to receive(:call).and_return(asset)
      end

      it "delegates to Assets::SingleSync with correct arguments" do
        described_class.perform_now(symbol, name, category)
        expect(Assets::SingleSync).to have_received(:call).with(symbol: symbol, name: name, category: category)
      end

      it "broadcasts row update via Turbo Streams" do
        described_class.perform_now(symbol, name, category)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
          "assets",
          hash_including(target: "asset_row_#{symbol}")
        )
      end

      it "broadcasts success toast via Turbo Streams" do
        described_class.perform_now(symbol, name, category)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
          "assets",
          hash_including(target: "toast_container")
        )
      end
    end

    context "when SingleSync raises a StandardError" do
      before do
        allow(Assets::SingleSync).to receive(:call).and_raise(StandardError, "Import failed")
      end

      it "broadcasts error toast" do
        expect { described_class.perform_now(symbol, name, category) }.to raise_error(StandardError)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
          "assets",
          hash_including(target: "toast_container")
        )
      end

      it "broadcasts asset actions reset" do
        expect { described_class.perform_now(symbol, name, category) }.to raise_error(StandardError)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
          "assets",
          hash_including(target: "asset_row_#{symbol}_actions")
        )
      end

      it "re-raises the error" do
        expect do
          described_class.perform_now(symbol, name, category)
        end.to raise_error(StandardError, "Import failed")
      end
    end
  end
end
