# frozen_string_literal: true

# Cloudflare gives the visitor's address in X-Forwarded-For and lets a Forwarded header of theirs through. Rails
# refuses a request in which the two differ.
Rack::Request.forwarded_priority = [:x_forwarded]
