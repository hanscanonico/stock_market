# frozen_string_literal: true

# To the admins only: a draft to post by hand, never posted for them.
class NotableEventMailer < ApplicationMailer
  helper :application, :articles, :average_crosses, :bear_markets, :corrections, :extremes, :markets, :record_highs,
         :notable_events

  def digest(user, ids)
    @digest = NotableEvents::Digest.build(ids: ids)
    return if @digest.stories.empty? || !user.admin?

    title = view_context.notable_event_title(@digest.stories.first)
    mail(to: user.email, subject: t(".subject", title: title, count: @digest.stories.size - 1))
  end
end
