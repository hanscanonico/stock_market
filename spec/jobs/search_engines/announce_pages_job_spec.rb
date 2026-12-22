# frozen_string_literal: true

require "rails_helper"

RSpec.describe SearchEngines::AnnouncePagesJob do
  include ActiveJob::TestHelper

  [SearchEngines::IndexNowService::SubmissionError, ActiveRecord::Deadlocked].each do |error|
    it "tries again an hour after #{error.name.demodulize}, so no page goes out twice in a row" do
      allow(SearchEngines::AnnouncePagesService).to receive(:call).and_raise(error)

      in_an_hour = a_value_within(10.minutes).of(1.hour.from_now)
      expect { described_class.perform_now }.to have_enqueued_job(described_class).on_queue("maintenance").at(in_an_hour)
    end
  end

  it "is scheduled every day, after the day's prices and Arena results" do
    options = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml"))
                                              .dig("production", "announce_pages")
    task = SolidQueue::RecurringTask.from_configuration("announce_pages", **options.symbolize_keys)

    expect(task).to be_valid
    expect(task.next_time_after(Time.utc(2026, 12, 23))).to eq(Time.utc(2026, 12, 23, 12, 30))
  end
end
