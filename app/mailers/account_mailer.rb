# frozen_string_literal: true

# The emails about signing in: the links Devise sends, and a notice each time an account can be opened in a new way.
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
