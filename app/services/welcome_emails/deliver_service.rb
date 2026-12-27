# frozen_string_literal: true

module WelcomeEmails
  # Claims the step before queuing its email: a run that dies in between sends nothing rather than twice.
  class DeliverService
    include Callable

    def initialize(user, today: Date.current)
      @user = user
      @days = (today - user.welcome_emails_from).to_i
    end

    def call
      index = WelcomeEmail::STEPS.index { it.due_on?(@days) }
      return unless index && claim(index)

      email = WelcomeEmail::STEPS[index]
      WelcomeMailer.public_send(email.step, @user).deliver_later unless email.done_by?(@user)
    end

    private

    # Under the row's lock, so that two runs can't both claim it.
    def claim(index)
      @user.with_lock { @user.welcome_emails_step <= index && @user.update_column(:welcome_emails_step, index + 1) }
    end
  end
end
