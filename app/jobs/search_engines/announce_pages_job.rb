# frozen_string_literal: true

module SearchEngines
  class AnnouncePagesJob < ApplicationJob
    queue_as :maintenance

    # A deadlock comes after the submission: ApplicationJob's quick retry would send the same pages again at once.
    retry_on IndexNowService::SubmissionError, ActiveRecord::Deadlocked, wait: 1.hour, attempts: 3

    def perform
      Rails.logger.info("[AnnouncePagesJob] Told search engines about #{AnnouncePagesService.call} pages")
    end
  end
end
