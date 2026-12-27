# frozen_string_literal: true

module WelcomeEmails
  # Moves the member past each step it sends or skips, before queuing the email: a run that dies in between sends
  # nothing rather than twice.
  class DeliverService
    include Callable

    def initialize(user, today: Date.current)
      @user = user
      @days = (today - user.welcome_emails_from).to_i
    end

    def call
      step = @user.welcome_emails_step
      while (email = WelcomeEmail.at(step)) && email.day <= @days
        sending = email.due_on?(@days) && !email.done_by?(@user)
        return unless claim(step)
        return WelcomeMailer.public_send(email.step, @user).deliver_later if sending

        step += 1
      end
    end

    private

    # Under the row's lock, so that two runs can't both move past the same step.
    def claim(step)
      @user.with_lock { @user.welcome_emails_step == step && @user.update_column(:welcome_emails_step, step + 1) }
    end
  end
end
