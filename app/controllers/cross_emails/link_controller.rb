# frozen_string_literal: true

module CrossEmails
  # The pages behind the links of the emails. Opening one only asks, since mail filters open links too; its form posts
  # with the CSRF token, and the layout's referrer policy keeps the Origin the check needs. Any browser may open them.
  class LinkController < ApplicationController
    layout "private_link"

    private

    # Whatever the address it was reached at.
    def private_link? = true

    def request_locale = link_locale || super

    def page_preview? = true
  end
end
