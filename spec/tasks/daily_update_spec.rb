# frozen_string_literal: true

require "rails_helper"

RSpec.describe "data:daily_update rake task" do
  before do
    Rake::Task["data:daily_update"].reenable
  end

  describe "data:daily_update" do
    it "triggers DailyAssetUpdateJob" do
      expect(DailyAssetUpdateJob).to receive(:perform_later)

      Rake::Task["data:daily_update"].invoke
    end

    it "outputs success message" do
      allow(DailyAssetUpdateJob).to receive(:perform_later)

      expect do
        Rake::Task["data:daily_update"].invoke
      end.to output(/Triggering daily asset update job/).to_stdout
    end

    it "handles job queuing errors" do
      allow(DailyAssetUpdateJob).to receive(:perform_later).and_raise(StandardError.new("Redis error"))

      expect do
        Rake::Task["data:daily_update"].invoke
      end.to raise_error(StandardError, "Redis error")
    end
  end
end
