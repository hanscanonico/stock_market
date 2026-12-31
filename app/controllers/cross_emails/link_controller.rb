# frozen_string_literal: true

module CrossEmails
  # The pages behind the links of the emails. Opening one only asks, since mail filters open links too; the token is
  # what allows the post, which the layout's no-referrer sends with a null Origin. Any browser may open them.
  class LinkController < ApplicationController
    layout "private_link"
    skip_forgery_protection only: :create

    private

    def request_locale = link_locale || super

    def page_preview? = true
  end
end
