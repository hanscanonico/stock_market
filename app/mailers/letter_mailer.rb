# frozen_string_literal: true

# Each email takes the letter, whose address and language are those it was written with.
class LetterMailer < ApplicationMailer
  helper :application, :articles, :corrections, :letters

  def confirmation(letter)
    @letter = letter
    mail(to: letter.email)
  end

  def arrival(letter)
    @arrival = Letters::Arrival.build(letter)
    mail(to: letter.email, subject: default_i18n_subject(fall: letter.fall))
  end

  def reminder(letter)
    @letter = letter
    mail(to: letter.email, subject: default_i18n_subject(fall: letter.fall))
  end
end
