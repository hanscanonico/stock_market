# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::UpdateService do
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let(:service) { described_class.new(stock) }

  describe "#call" do
    context "when stock has no existing data" do
      it "runs full import" do
        expect(service).to receive(:run_full_import)
        expect(service).not_to receive(:run_incremental_import)

        service.call
      end
    end

    context "when stock has existing data" do
      before do
        create(:stock_value, asset: stock, date: Date.current)
      end

      it "runs incremental import" do
        expect(service).to receive(:run_incremental_import)
        expect(service).not_to receive(:run_full_import)

        service.call
      end
    end

    it "logs start and completion messages" do
      allow(service).to receive(:run_full_import)

      expect(Rails.logger).to receive(:info).with("🔄 Updating asset data for AAPL (Apple Inc.)")
      expect(Rails.logger).to receive(:info).with("✅ Asset update completed for AAPL")

      service.call
    end

    it "handles errors gracefully" do
      allow(service).to receive(:run_full_import).and_raise(StandardError.new("Import failed"))

      expect(Rails.logger).to receive(:error).with(/Failed to update asset AAPL: Import failed/)

      expect do
        service.call
      end.to raise_error(StandardError, "Import failed")
    end

    it "leaves Sentry reporting to the owning job" do
      allow(service).to receive(:run_full_import).and_raise(StandardError.new("Import failed"))
      allow(Sentry).to receive(:initialized?).and_return(true)

      expect(Sentry).not_to receive(:capture_exception)

      expect { service.call }.to raise_error(StandardError, "Import failed")
    end
  end

  describe "#new_asset?" do
    context "when stock has no values" do
      it "returns true" do
        expect(service.send(:new_asset?)).to be true
      end
    end

    context "when stock has values" do
      it "returns false" do
        create(:stock_value, asset: stock)
        expect(service.send(:new_asset?)).to be false
      end
    end
  end
end
