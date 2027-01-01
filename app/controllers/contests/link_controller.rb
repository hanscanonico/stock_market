# frozen_string_literal: true

module Contests
  # The pages behind a contest's three links, where the token stands for an account. It comes as a parameter, which the
  # logs and Sentry filter; the pages load no analytics and give other sites no address (ADR 0069).
  class LinkController < ApplicationController
    before_action :keep_private
    helper_method :picks

    private

    def private_link? = true

    # Its pages speak the language of the page that started the contest, whatever each browser asks for.
    def request_locale = link_contest&.locale&.to_sym || super

    def link_contest = @link_contest ||= Contest.from_join_token(token)

    # A link is opened from a messaging app, whose preview claims to be an old browser.
    def page_preview? = true

    def keep_private
      no_store
      response.headers["X-Robots-Tag"] = "noindex"
    end

    # The same page for a made-up token and for a contest deleted: it says nothing of which.
    def gone = render("contests/boards/gone", status: :not_found, formats: :html)

    def token = params[:token].to_s

    # The player's picks as typed, or as last saved.
    def picks(saved: false) = Asset.where(id: saved ? @player.asset_ids_was : @player.asset_ids).to_a

    def picks_params
      attributes = params.expect(contest_player: [:nickname, { asset_ids: [] }])
      params[:pick_for_me] ? attributes.merge(asset_ids: RandomPicks.draw) : attributes
    end
  end
end
