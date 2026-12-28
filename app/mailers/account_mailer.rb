# frozen_string_literal: true

# A member hears of each new way to open their account: whatever adds one sends its notice from here.
class AccountMailer < Devise::Mailer
  self.delivery_job = AccountEmailJob
  helper :contact

  def email_changed(user, new_email, opts = {})
    @new_email = new_email
    super(user, opts)
  end

  def google_connected(user, google_email)
    @google_email = google_email
    devise_mail(user, :google_connected)
  end

  def assistant_connected(user, name)
    @name = name
    devise_mail(user, :assistant_connected)
  end
end
