# frozen_string_literal: true

module SearchEngines
  class AnnouncePagesJob < ApplicationJob
    queue_as :maintenance

    retry_on IndexNowService::SubmissionError, wait: 1.hour, attempts: 3

    def perform
      Rails.logger.info("[AnnouncePagesJob] Told search engines about #{AnnouncePagesService.call} pages")
    end
  end
end
