# frozen_string_literal: true

# Emails the admins the events of the markets that a page of the site covers (docs/adr/0048-notable-events.md).
class NotableEventsJob < ApplicationJob
  queue_as :notifications
  limits_concurrency key: "notable_events", duration: 30.minutes

  # Long enough for an import that fails over a long weekend: the event is found late, with its own date.
  LOOKBACK = 10.days
  # Until an event is kept, as on the first deploy, the days before are history and not news.
  FIRST_LOOKBACK = 2.days

  def perform
    NotableEvents::FindService.call(since: since).each { |event| NotableEvent.note(**event) }
    NotableEvents::EmailService.call
  end

  private

  # Never before the first event kept: what happened before the emails began stays history.
  def since
    first = NotableEvent.minimum(:occurred_on) or return FIRST_LOOKBACK.ago.to_date

    [LOOKBACK.ago.to_date, first].max
  end
end
