# frozen_string_literal: true

module Letters
  # Queues the letters whose fall has come, oldest confirmed first, then the yearly reminders, within the emails left
  # for the day: the others wait for the next run.
  class DispatchService
    include Callable

    def call
      left = LetterTally.letters_left_today
      arrivals = due.order(:confirmed_at, :id).limit(left).ids
      reminders = Letter.reminder_due.where.not(id: due).order(:confirmed_at, :id).limit(left - arrivals.size).ids
      jobs = arrivals.map { |id| LetterDeliveryJob.new(id, "arrival") }
      ActiveJob.perform_all_later(jobs + reminders.map { |id| LetterDeliveryJob.new(id, "reminder") })
    end

    private

    def due
      @due ||= Letter::FALLS.map { |size| Letter.due(size, Fall.new(size).entered_on) }.reduce(:or)
    end
  end
end
