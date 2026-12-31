# frozen_string_literal: true

module NotableEvents
  # One email a day at most, to each admin, with the events not yet sent. Each is sent once.
  class EmailService
    include Callable

    # Marked once queued, under the rows' lock: a failure leaves them to the next run, whose copy the mail server drops
    # by its key of the day.
    def call
      today = Date.current
      NotableEvent.transaction do
        events = NotableEvent.pending.lock.to_a
        next if events.empty? || NotableEvent.exists?(emailed_on: today)

        ids = events.map(&:id)
        User.admin.find_each do |user|
          NotableEventMailer.with(delivery_id: "notable-events-#{today}-#{user.id}").digest(user, ids).deliver_later
        end
        events.each { it.update!(emailed_on: today) }
      end
    end
  end
end
