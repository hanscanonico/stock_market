# frozen_string_literal: true

module Arena
  class FollowMailer < ApplicationMailer
    helper :arena_numbers, :arena_results, :arena_examples

    def moves(user, follow_ids)
      @follows = user.arena_follows.where(id: follow_ids).current
      return if @follows.empty? # stopped since the email was queued

      subject = @follows.many? ? t("arena.follow_mailer.moves.subject", count: @follows.size) : @follows.first.news
      recurring_mail("arena_follows", user, subject: subject)
    end
  end
end
