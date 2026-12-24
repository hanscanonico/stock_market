# frozen_string_literal: true

module Arena
  class FollowMailer < ApplicationMailer
    helper :application, :instrument_prices, :live_quotes
    helper :arena_numbers, :arena_results, :arena_examples, :arena_follows

    after_deliver :note_announcements, if: -> { action_name == "upcoming" }

    def moves(user, follow_ids) = about(user, follow_ids, &:news)
    def called_off(user, follow_ids) = about(user, follow_ids, &:cancellation)

    # +trades+ as { follow_id:, price:, at: }, at the prices that announced them.
    def upcoming(user, trades)
      @prices = trades.index_by { |trade| trade[:follow_id] }
      about(user, @prices.keys, &:announcement)
    end

    private

    # Once the email has left: one that fails is tried again by the next run, or its trade told at 12:00 UTC.
    def note_announcements
      @follows.each { |follow| follow.announced!(@prices[follow.id][:at].to_date) }
    end

    # By ids: one that the user stopped since the email was queued is left out.
    def about(user, follow_ids)
      @follows = user.arena_follows.where(id: follow_ids).current
      return if @follows.empty?

      several = t("arena.follow_mailer.#{action_name}.subject", count: @follows.size) if @follows.many?
      recurring_mail("arena_follows", user, subject: several || yield(@follows.first))
    end
  end
end
