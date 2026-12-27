# frozen_string_literal: true

class WelcomeMailer < ApplicationMailer
  helper :application, :subscriptions

  def first_alert(user) = welcome(user)

  def watchlist(user) = welcome(user)

  def saved_screen(user) = welcome(user)

  def pro(user) = welcome(user)

  private

  # Nothing if the member stopped the series since this one was queued.
  def welcome(user)
    @user = user
    recurring_mail("welcome", user, subject: default_i18n_subject) if user.welcome_emails_from
  end
end
