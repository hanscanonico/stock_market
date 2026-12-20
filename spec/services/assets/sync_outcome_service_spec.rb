# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::SyncOutcomeService do
  let(:symbol) { "OUTCM" }
  let(:attempt) { AssetSyncAttempt.find_by!(symbol: symbol) }

  before do
    allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
    allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
  end

  def row_broadcast(**symbol_data)
    have_received(:broadcast_replace_to).with(
      "assets", hash_including(target: "asset_row_#{symbol}", locals: { symbol_data: hash_including(symbol_data) })
    )
  end

  def toast(type)
    have_received(:broadcast_append_to)
      .with("assets", hash_including(target: "toast_container", locals: hash_including(type: type)))
  end

  context "with a successful sync" do
    let(:asset) { create(:stock, symbol: symbol, name: "Outcome Inc.", last_synced_at: Time.current) }
    let(:data_updated_events) do
      OutboxEvent.where(event_type: OutboxEvent::ASSET_DATA_UPDATED, aggregate_id: asset.id)
    end

    def record(**)
      described_class.call(symbol: symbol, name: "Outcome Inc.", category: "stock", asset: asset, **)
    end

    it "records the attempt with its data horizon, tallies the run and emits one data-updated event" do
      create(:stock_value, asset: asset, date: Date.new(2024, 1, 2))
      run = create(:asset_sync_run, total_count: 1)

      record(attempt_number: 2, run_id: run.id)

      expect(attempt).to have_attributes(status: "succeeded", attempt_number: 2, data_through: Date.new(2024, 1, 2))
      expect(run.reload.succeeded_count).to eq(1)
      expect(data_updated_events.count).to eq(1)
    end

    it "re-renders the admin row from the asset, without a toast" do
      create(:stock_value, asset: asset, date: Date.new(2024, 1, 2))

      record

      expect(Turbo::StreamsChannel).to row_broadcast(synced: true, asset_id: asset.id, asset_values_count: 1)
      expect(Turbo::StreamsChannel).not_to have_received(:broadcast_append_to)
    end

    context "with an admin asking to be told" do
      it "announces the import in a success toast" do
        record(announce: true)

        expect(Turbo::StreamsChannel).to toast("success")
      end
    end

    context "with an attempt row that cannot be written" do
      before { allow(AssetSyncAttempt).to receive(:create!).and_raise(ActiveRecord::StatementInvalid, "db blip") }

      it "still emits the data-updated event without raising" do
        expect { record }.not_to raise_error
        expect(data_updated_events.count).to eq(1)
      end
    end

    context "with a data horizon that cannot be read" do
      before { allow(asset).to receive(:asset_values).and_raise(ActiveRecord::StatementInvalid, "db blip") }

      it "records the success without one and still emits the event" do
        expect { record }.not_to raise_error
        expect(attempt).to have_attributes(status: "succeeded", data_through: nil)
        expect(data_updated_events.count).to eq(1)
      end
    end

    context "with an outbox event that cannot be written" do
      before do
        allow(OutboxEvent).to receive(:record_asset_data_updated!).and_raise(ActiveRecord::StatementInvalid, "blip")
      end

      it "keeps the attempt row without raising" do
        expect { record }.not_to raise_error
        expect(attempt).to be_status_succeeded
      end
    end

    context "with a broadcast that cannot be sent" do
      before { allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to).and_raise(StandardError, "cable down") }

      it "keeps the attempt row and the event without raising" do
        expect { record }.not_to raise_error
        expect(attempt).to be_status_succeeded
        expect(data_updated_events.count).to eq(1)
      end
    end
  end

  context "with a final failure" do
    let(:error) { ArgumentError.new("x" * 2000) }

    def record(**)
      described_class.call(symbol: symbol, name: "Outcome Inc.", category: "stock", error: error, **)
    end

    it "records the error, truncated, against an asset that may not exist" do
      record

      expect(attempt).to have_attributes(status: "failed", asset: nil, category: "stock", error_class: "ArgumentError")
      expect(attempt.error_message.length).to eq(1000)
    end

    it "tallies the run and emits no data-updated event" do
      run = create(:asset_sync_run, total_count: 1)

      record(run_id: run.id)

      expect(run.reload.failed_count).to eq(1)
      expect(OutboxEvent.where(event_type: OutboxEvent::ASSET_DATA_UPDATED)).to be_empty
    end

    it "shows the row as never synced and tells the operator why" do
      record

      expect(Turbo::StreamsChannel).to row_broadcast(synced: false, asset_id: nil, name: "Outcome Inc.")
      expect(Turbo::StreamsChannel).to toast("error")
    end

    context "with an asset already synced" do
      let!(:existing) { create(:stock, symbol: symbol, custom_name: "Mine", asset_values_count: 500) }

      it "re-renders the row from what is stored, keeping its Edit button" do
        record

        expect(Turbo::StreamsChannel)
          .to row_broadcast(synced: true, asset_id: existing.id, asset_values_count: 500, custom_name: "Mine")
      end
    end

    describe "Sentry reporting" do
      before do
        allow(Sentry).to receive(:initialized?).and_return(true)
        allow(Sentry).to receive(:capture_exception)
      end

      it "reports the error with its attempt" do
        record(attempt_number: 3)

        expect(Sentry).to have_received(:capture_exception)
          .with(error, extra: { symbol: symbol, category: "stock", attempt: 3 }).once
      end

      context "with a source that has no data" do
        let(:error) { PriceSources::NoDataError.new("no data") }

        it "does not report, since it is a data problem rather than a bug" do
          record

          expect(Sentry).not_to have_received(:capture_exception)
        end
      end
    end

    context "with an attempt row that cannot be written" do
      before { allow(AssetSyncAttempt).to receive(:create!).and_raise(ActiveRecord::StatementInvalid, "db blip") }

      it "does not raise" do
        expect { record }.not_to raise_error
      end
    end
  end
end
